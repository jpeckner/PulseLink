// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import CoreBluetooth
import Foundation
import Testing

@testable import Runner

struct ScanActionTests {
    @Test(arguments: [
        (CBManagerState.poweredOn, ScanAction.scan),
        (.poweredOff, .fail(.poweredOff)),
        (.unauthorized, .fail(.unauthorized)),
        (.unsupported, .fail(.unsupported)),
        (.unknown, .wait),
        (.resetting, .wait),
    ])
    func eachBluetoothStateHasAnAction(
        state: CBManagerState,
        action: ScanAction
    ) {
        #expect(ScanAction(state: state) == action)
    }
}

struct ConnectActionTests {
    @Test(arguments: [
        (CBManagerState.poweredOn, ConnectAction.connect),
        (.poweredOff, .fail(.poweredOff)),
        (.unauthorized, .fail(.unauthorized)),
        (.unsupported, .fail(.unsupported)),
        (.unknown, .wait),
        (.resetting, .reset),
    ])
    func eachBluetoothStateHasAnAction(
        state: CBManagerState,
        action: ConnectAction
    ) {
        #expect(ConnectAction(state: state) == action)
    }

    // iOS calls no disconnect callback when Bluetooth goes off or restarts,
    // so StrapConnection reports the drop itself in these states.
    @Test(arguments: [
        (ConnectAction.connect, false),
        (.wait, false),
        (.fail(.poweredOff), true),
        (.fail(.unauthorized), true),
        (.fail(.unsupported), true),
        (.reset, true),
    ])
    func dropsAConnectedStrapWhenBluetoothGoesOffOrRestarts(
        action: ConnectAction,
        drops: Bool
    ) {
        #expect(action.dropsConnection == drops)
    }
}

struct BatteryPercentTests {
    @Test func readsTheFirstByte() {
        #expect(StrapConnection.batteryPercent(from: Data([0x55])) == 85)
    }

    @Test func passesOnAnyByteForDartToCheck() {
        #expect(StrapConnection.batteryPercent(from: Data([0xFF])) == 255)
    }

    @Test func hasNoLevelForAnEmptyValue() {
        #expect(StrapConnection.batteryPercent(from: Data()) == nil)
    }
}

struct DiscoveryFailureTests {
    @Test func anErrorMeansTheStrapCouldNotBeReached() {
        #expect(StrapConnection.discoveryFailure(hadError: true) == .unreachable)
    }

    @Test func noErrorMeansTheStrapHasNoHeartRate() {
        #expect(StrapConnection.discoveryFailure(hadError: false) == .notAHeartRateStrap)
    }
}

struct StrapNameTests {
    @Test func prefersTheAdvertisedName() {
        #expect(CentralScan.strapName(advertised: "TICKR", cached: "Old name") == "TICKR")
    }

    @Test func fallsBackToTheCachedName() {
        #expect(CentralScan.strapName(advertised: nil, cached: "Polar H10") == "Polar H10")
    }

    @Test func hasNoNameWhenThereIsNone() {
        #expect(CentralScan.strapName(advertised: nil, cached: nil) == nil)
    }
}

struct BluetoothStateStepTests {
    @Test(arguments: [
        (ConnectAction.connect, false, BluetoothStateStep.startConnecting),
        (.connect, true, .nothing),
        (.fail(.poweredOff), false, .fail(.poweredOff)),
        (.fail(.unauthorized), true, .fail(.unauthorized)),
        (.wait, false, .nothing),
        (.wait, true, .nothing),
        (.reset, false, .forgetStrap),
        (.reset, true, .forgetStrap),
    ])
    func whileConnectingTheActionDecides(
        action: ConnectAction,
        hasStrap: Bool,
        step: BluetoothStateStep
    ) {
        #expect(BluetoothStateStep(action: action, isConnecting: true, hasStrap: hasStrap) == step)
    }

    // iOS calls no disconnect callback when Bluetooth goes off or restarts,
    // so the drop is reported here.
    @Test(arguments: [
        (ConnectAction.connect, BluetoothStateStep.nothing),
        (.wait, .nothing),
        (.fail(.poweredOff), .reportDrop),
        (.reset, .reportDrop),
    ])
    func onceConnectedLosingBluetoothReportsADrop(
        action: ConnectAction,
        step: BluetoothStateStep
    ) {
        #expect(BluetoothStateStep(action: action, isConnecting: false, hasStrap: true) == step)
    }

    @Test(arguments: [ConnectAction.connect, .wait, .fail(.poweredOff), .reset])
    func withNoStrapAndNoAttemptThereIsNothingToDo(action: ConnectAction) {
        #expect(BluetoothStateStep(action: action, isConnecting: false, hasStrap: false) == .nothing)
    }
}

struct DisconnectStepTests {
    @Test(arguments: [false, true])
    func anotherStrapDisconnectingIsIgnored(isConnecting: Bool) {
        #expect(DisconnectStep(isCurrentStrap: false, isConnecting: isConnecting) == .ignore)
    }

    @Test func droppingWhileConnectingFailsTheAttempt() {
        #expect(DisconnectStep(isCurrentStrap: true, isConnecting: true) == .failConnecting)
    }

    @Test func droppingAfterConnectingIsReported() {
        #expect(DisconnectStep(isCurrentStrap: true, isConnecting: false) == .reportDrop)
    }
}

struct StrapCharacteristicTests {
    @Test(arguments: [
        ("2A37", StrapCharacteristic.heartRateMeasurement),
        ("2A19", .batteryLevel),
        ("2A00", .other),
    ])
    func recognizesTheCharacteristicsTheAppReads(
        id: String,
        characteristic: StrapCharacteristic
    ) {
        #expect(StrapCharacteristic(id: id) == characteristic)
    }
}

struct NotificationsStepTests {
    @Test func heartRateNotificationsOnConnects() {
        let step = NotificationsStep(characteristic: .heartRateMeasurement, hadError: false, isNotifying: true)
        #expect(step == .connected)
    }

    @Test func anErrorFailsAsUnreachable() {
        let step = NotificationsStep(characteristic: .heartRateMeasurement, hadError: true, isNotifying: false)
        #expect(step == .fail(.unreachable))
    }

    @Test func notificationsStillOffWithoutAnErrorFailAsNotAHeartRateStrap() {
        let step = NotificationsStep(characteristic: .heartRateMeasurement, hadError: false, isNotifying: false)
        #expect(step == .fail(.notAHeartRateStrap))
    }

    @Test(arguments: [StrapCharacteristic.batteryLevel, .other])
    func otherCharacteristicsNeverAffectConnecting(characteristic: StrapCharacteristic) {
        for hadError in [false, true] {
            let step = NotificationsStep(characteristic: characteristic, hadError: hadError, isNotifying: false)
            #expect(step == .ignore)
        }
    }
}

struct StrapValueTests {
    @Test func aMeasurementPassesItsBytesThroughUntouched() {
        let bytes = Data([0x16, 72, 0x10, 0x03])
        let value = StrapValue(characteristic: .heartRateMeasurement, value: bytes, isConnecting: false)
        #expect(value == .heartRate(bytes))
    }

    @Test func aBatteryLevelBecomesItsPercentage() {
        let value = StrapValue(characteristic: .batteryLevel, value: Data([85]), isConnecting: false)
        #expect(value == .batteryLevel(85))
    }

    @Test func anEmptyBatteryLevelIsIgnored() {
        let value = StrapValue(characteristic: .batteryLevel, value: Data(), isConnecting: false)
        #expect(value == .ignore)
    }

    @Test(arguments: [StrapCharacteristic.heartRateMeasurement, .batteryLevel])
    func valuesWhileStillConnectingAreIgnored(characteristic: StrapCharacteristic) {
        let value = StrapValue(characteristic: characteristic, value: Data([0, 72]), isConnecting: true)
        #expect(value == .ignore)
    }

    @Test(arguments: [StrapCharacteristic.heartRateMeasurement, .batteryLevel])
    func aMissingValueIsIgnored(characteristic: StrapCharacteristic) {
        #expect(StrapValue(characteristic: characteristic, value: nil, isConnecting: false) == .ignore)
    }

    @Test func anotherCharacteristicIsIgnored() {
        #expect(StrapValue(characteristic: .other, value: Data([1]), isConnecting: false) == .ignore)
    }
}
