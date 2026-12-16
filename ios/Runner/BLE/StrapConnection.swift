// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import CoreBluetooth

/// How a connection attempt ended. `Sendable`, so it can leave `BleActor`;
/// `BleStrapLink` turns it into Pigeon's `BleConnectResult`.
enum StrapConnectOutcome: Equatable, Sendable {
    /// Connected, and subscribed to Heart Rate Measurement notifications.
    case connected
    /// `disconnect()`, or a newer `connect`, ended the attempt first.
    case cancelled
    /// Couldn't connect, for this reason.
    case failed(BleConnectFailureReason)
}

/// Connects to one strap at a time, subscribes to its Heart Rate
/// Measurement characteristic (0x2A37), and sends each notification to Dart.
///
/// Runs on `BleActor`, off the main thread, like `CentralScan`: Flutter's
/// calls and CoreBluetooth's callbacks share this state, and the actor
/// keeps them from racing. CoreBluetooth calls the delegate methods below
/// on `BleActor.queue` because the manager is created with it, and each
/// runs on the actor with `BleActor.runOnQueue`. Events reach Dart through `DartEvents`, which hops to the
/// main thread only to send them.
///
/// It has its own `CBCentralManager`, separate from `CentralScan`'s, which
/// Apple allows. Milestone 7's reliability work (reconnecting, staying
/// connected in the background) is the time to share one.
@BleActor
final class StrapConnection: NSObject {
    /// How long to wait for a strap before calling it unreachable.
    /// CoreBluetooth never gives up on a connection attempt by itself.
    private static let connectTimeoutNanoseconds: UInt64 = 10_000_000_000

    private let heartRateService = CBUUID(string: "180D")
    private let heartRateMeasurement = StrapCharacteristic.heartRateMeasurementId
    // Optional: a strap without it connects the same, with no battery level.
    private let batteryService = CBUUID(string: "180F")
    private let batteryLevel = StrapCharacteristic.batteryLevelId

    /// Created on the first connection rather than at launch, like
    /// `CentralScan`'s.
    private var central: CBCentralManager?

    /// The strap being connected to, or connected; nil otherwise.
    private var strap: CBPeripheral?

    /// The attempt in progress, and how to finish it; nil otherwise.
    private var pending: PendingConnect?

    /// Ends the attempt in progress as unreachable once it's taken too long.
    private var timeout: Task<Void, Never>?

    private struct PendingConnect {
        let strapId: UUID
        let continuation: CheckedContinuation<StrapConnectOutcome, Never>
    }

    /// Where a delegate call that arrives off `BleActor.queue` is reported.
    private let tracker: any ErrorTracker

    /// Where strap events go, on the main thread.
    private let events: DartEvents<BleStrapEvent>

    /// `nonisolated` so `BleStrapLink`, which has no actor isolation, can
    /// create one. It only sets up the properties above, which needs no
    /// particular thread.
    nonisolated init(
        tracker: any ErrorTracker,
        events: DartEvents<BleStrapEvent>
    ) {
        self.tracker = tracker
        self.events = events

        super.init()
    }

    /// Connects to the strap with `strapId` (from `BleStrapFound`) and
    /// subscribes to its heart rate. Ends any earlier connection or attempt
    /// first, which then finishes as `.cancelled`.
    func connect(strapId: String) async -> StrapConnectOutcome {
        disconnect()
        guard let id = UUID(uuidString: strapId) else {
            // Not an id iOS gave us, so there's no strap to reach.
            return .failed(.unreachable)
        }

        return await withCheckedContinuation { continuation in
            // `finish` is the only place that resumes this, and it takes
            // `pending` out first, so it's resumed exactly once.
            pending = PendingConnect(strapId: id, continuation: continuation)
            timeout = Task { [weak self] in
                do {
                    try await Task.sleep(nanoseconds: Self.connectTimeoutNanoseconds)
                } catch {
                    // Cancelled because the attempt already finished.
                    return
                }

                self?.finish(outcome: .failed(.unreachable))
            }

            if central != nil {
                bluetoothStateChanged()
            } else {
                // CoreBluetooth calls the delegate methods on the queue it's
                // given, which BleActor's isolation relies on. Its first state
                // arrives in centralManagerDidUpdateState.
                central = CBCentralManager(
                    delegate: self,
                    queue: BleActor.queue
                )
            }
        }
    }

    /// Disconnects, ending an attempt in progress as `.cancelled`. Does
    /// nothing when not connected.
    func disconnect() {
        finish(outcome: .cancelled)
        dropStrap()
    }

    /// The battery level a Battery Level value holds: its first byte, which
    /// Dart checks is a percentage. Nil for an empty value.
    nonisolated static func batteryPercent(from value: Data) -> Int? {
        value.first.map { Int($0) }
    }

    /// Why finding the strap's heart rate failed. An error from CoreBluetooth
    /// means the strap couldn't be asked (it dropped out mid-way, or didn't
    /// answer), so it counts as unreachable, and trying again may work. Only
    /// a strap that answered without one has no heart rate to offer.
    nonisolated static func discoveryFailure(hadError: Bool) -> BleConnectFailureReason {
        hadError ? .unreachable : .notAHeartRateStrap
    }
}

// CBCentralManagerDelegate sets these methods' parameter labels,
// including `_`.
// swiftlint:disable no_unnamed_parameters
/// CoreBluetooth reports Bluetooth state, and connections to the strap,
/// here, on `BleActor.queue`. Each method copies what it needs into
/// `Sendable` values and runs the rest on the actor with
/// `BleActor.runOnQueue`; see `CentralScan`'s delegate methods.
extension StrapConnection: CBCentralManagerDelegate {
    nonisolated func centralManagerDidUpdateState(_ central: CBCentralManager) {
        BleActor.runOnQueue(reportingTo: tracker) {
            bluetoothStateChanged()
        }
    }

    nonisolated func centralManager(
        _ central: CBCentralManager,
        didConnect peripheral: CBPeripheral
    ) {
        let id = peripheral.identifier
        BleActor.runOnQueue(reportingTo: tracker) {
            strapConnected(id: id)
        }
    }

    nonisolated func centralManager(
        _ central: CBCentralManager,
        didFailToConnect peripheral: CBPeripheral,
        error: (any Error)?
    ) {
        let id = peripheral.identifier
        BleActor.runOnQueue(reportingTo: tracker) {
            if isCurrentStrap(id: id) {
                finish(outcome: .failed(.unreachable))
            }
        }
    }

    nonisolated func centralManager(
        _ central: CBCentralManager,
        didDisconnectPeripheral peripheral: CBPeripheral,
        error: (any Error)?
    ) {
        let id = peripheral.identifier
        BleActor.runOnQueue(reportingTo: tracker) {
            strapDisconnected(id: id)
        }
    }
}

// swiftlint:enable no_unnamed_parameters

// CBPeripheralDelegate sets these methods' parameter labels, including
// `_`.
// swiftlint:disable no_unnamed_parameters
/// CoreBluetooth reports what it finds on the strap, and its notifications,
/// here, on `BleActor.queue`. Like the methods above, each runs on the
/// actor with `BleActor.runOnQueue`.
extension StrapConnection: CBPeripheralDelegate {
    nonisolated func peripheral(
        _ peripheral: CBPeripheral,
        didDiscoverServices error: (any Error)?
    ) {
        let id = peripheral.identifier
        let hadError = error != nil
        BleActor.runOnQueue(reportingTo: tracker) {
            servicesDiscovered(id: id, hadError: hadError)
        }
    }

    nonisolated func peripheral(
        _ peripheral: CBPeripheral,
        didDiscoverCharacteristicsFor service: CBService,
        error: (any Error)?
    ) {
        let id = peripheral.identifier
        let serviceId = service.uuid.uuidString
        let hadError = error != nil
        BleActor.runOnQueue(reportingTo: tracker) {
            characteristicsDiscovered(id: id, serviceId: serviceId, hadError: hadError)
        }
    }

    nonisolated func peripheral(
        _ peripheral: CBPeripheral,
        didUpdateNotificationStateFor characteristic: CBCharacteristic,
        error: (any Error)?
    ) {
        let id = peripheral.identifier
        let characteristicId = characteristic.uuid.uuidString
        let hadError = error != nil
        let isNotifying = characteristic.isNotifying
        BleActor.runOnQueue(reportingTo: tracker) {
            notificationsChanged(
                id: id,
                characteristicId: characteristicId,
                hadError: hadError,
                isNotifying: isNotifying
            )
        }
    }

    nonisolated func peripheral(
        _ peripheral: CBPeripheral,
        didUpdateValueFor characteristic: CBCharacteristic,
        error: (any Error)?
    ) {
        let id = peripheral.identifier
        let characteristicId = characteristic.uuid.uuidString
        let value = characteristic.value
        BleActor.runOnQueue(reportingTo: tracker) {
            valueReceived(id: id, characteristicId: characteristicId, value: value)
        }
    }
}

// swiftlint:enable no_unnamed_parameters

private extension StrapConnection {
    func isCurrentStrap(id: UUID) -> Bool {
        strap?.identifier == id
    }

    /// Starts, fails or holds the attempt in progress, depending on the
    /// Bluetooth state, and notices Bluetooth going away mid-connection.
    func bluetoothStateChanged() {
        guard let central else {
            return
        }

        let step = BluetoothStateStep(
            action: ConnectAction(state: central.state),
            isConnecting: pending != nil,
            hasStrap: strap != nil
        )
        switch step {
        case .startConnecting:
            if let pending {
                startConnecting(to: pending.strapId, with: central)
            }

        case .fail(let reason):
            finish(outcome: .failed(reason))

        case .forgetStrap:
            strap = nil

        case .reportDrop:
            // Bluetooth going off or restarting drops the connection without
            // a disconnect callback.
            strap = nil
            events.send {
                BleStrapDisconnected()
            }

        case .nothing:
            break
        }
    }

    func startConnecting(
        to id: UUID,
        with central: CBCentralManager
    ) {
        // Finds a strap iOS has seen before, such as in a scan.
        guard let found = central.retrievePeripherals(withIdentifiers: [id]).first else {
            finish(outcome: .failed(.unreachable))
            return
        }

        strap = found
        found.delegate = self
        central.connect(found)
    }

    func strapConnected(id: UUID) {
        guard pending != nil,
            let strap,
            strap.identifier == id
        else {
            return
        }

        strap.discoverServices([heartRateService, batteryService])
    }

    func servicesDiscovered(
        id: UUID,
        hadError: Bool
    ) {
        guard pending != nil,
            let strap,
            strap.identifier == id
        else {
            return
        }

        guard !hadError,
            let service = strap.services?.first(where: { $0.uuid == heartRateService })
        else {
            finish(outcome: .failed(Self.discoveryFailure(hadError: hadError)))
            return
        }

        strap.discoverCharacteristics([heartRateMeasurement], for: service)
    }

    func characteristicsDiscovered(
        id: UUID,
        serviceId: String,
        hadError: Bool
    ) {
        if serviceId == batteryService.uuidString {
            // The battery level is optional: after an error there's just no
            // characteristic to read, and the strap stays connected.
            batteryCharacteristicsDiscovered(id: id)
            return
        }

        guard pending != nil,
            let strap,
            strap.identifier == id
        else {
            return
        }

        let measurement = strap.services?
            .first(where: { $0.uuid == heartRateService })?
            .characteristics?
            .first(where: { $0.uuid == heartRateMeasurement })
        guard !hadError,
            let measurement,
            measurement.properties.contains(.notify)
        else {
            finish(outcome: .failed(Self.discoveryFailure(hadError: hadError)))
            return
        }

        // Finishes in peripheral(_:didUpdateNotificationStateFor:error:).
        strap.setNotifyValue(true, for: measurement)
    }

    /// Finishes connecting once heart-rate notifications are on, then reads
    /// the battery level. The battery's own notifications don't affect
    /// connecting.
    func notificationsChanged(
        id: UUID,
        characteristicId: String,
        hadError: Bool,
        isNotifying: Bool
    ) {
        guard isCurrentStrap(id: id) else {
            return
        }

        switch StrapCharacteristic(id: characteristicId) {
        case .heartRateMeasurement:
            switch HeartRateNotificationsStep(hadError: hadError, isNotifying: isNotifying) {
            case .connected:
                finish(outcome: .connected)
                readBatteryLevel()

            case .fail(let reason):
                finish(outcome: .failed(reason))
            }

        case .batteryLevel,
             .other:
            // Battery notifications are only turned on after connecting, so
            // they never affect it, and a failure just means the level
            // won't update. No others are turned on.
            break
        }
    }

    /// Starts reading the battery level, if the strap has the Battery
    /// Service. Only once connected, so the battery never delays connecting.
    func readBatteryLevel() {
        guard pending == nil,
            let strap,
            let service = strap.services?.first(where: { $0.uuid == batteryService })
        else {
            return
        }

        strap.discoverCharacteristics([batteryLevel], for: service)
    }

    func batteryCharacteristicsDiscovered(id: UUID) {
        guard pending == nil,
            let strap,
            strap.identifier == id
        else {
            return
        }

        let level = strap.services?
            .first(where: { $0.uuid == batteryService })?
            .characteristics?
            .first(where: { $0.uuid == batteryLevel })
        guard let level else {
            return
        }

        // The value arrives in peripheral(_:didUpdateValueFor:error:), now and,
        // if the strap supports it, whenever it changes.
        strap.readValue(for: level)
        if level.properties.contains(.notify) {
            strap.setNotifyValue(true, for: level)
        }
    }

    func valueReceived(
        id: UUID,
        characteristicId: String,
        value: Data?
    ) {
        guard isCurrentStrap(id: id) else {
            return
        }

        let strapValue = StrapValue(
            characteristic: StrapCharacteristic(id: characteristicId),
            value: value,
            isConnecting: pending != nil
        )
        switch strapValue {
        case .heartRate(let bytes):
            events.send {
                BleHeartRateMeasurement(value: FlutterStandardTypedData(bytes: bytes))
            }

        case .batteryLevel(let percent):
            events.send {
                BleBatteryLevel(percent: Int64(percent))
            }

        case .ignore:
            break
        }
    }

    func strapDisconnected(id: UUID) {
        switch DisconnectStep(isCurrentStrap: isCurrentStrap(id: id), isConnecting: pending != nil) {
        case .ignore:
            break

        case .failConnecting:
            finish(outcome: .failed(.unreachable))

        case .reportDrop:
            strap = nil
            events.send {
                BleStrapDisconnected()
            }
        }
    }

    /// Ends the attempt in progress, if any, with `outcome`. Lets go of the
    /// strap unless it connected.
    func finish(outcome: StrapConnectOutcome) {
        guard let pending else {
            return
        }

        self.pending = nil
        timeout?.cancel()
        timeout = nil
        switch outcome {
        case .connected:
            break

        case .cancelled,
             .failed:
            dropStrap()
        }

        pending.continuation.resume(returning: outcome)
    }

    func dropStrap() {
        guard let strap else {
            return
        }

        self.strap = nil
        central?.cancelPeripheralConnection(strap)
    }
}
