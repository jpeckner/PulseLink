// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import Flutter
import UIKit

// UIApplicationDelegate and FlutterImplicitEngineDelegate set these
// methods' parameter labels, including `_`.
// swiftlint:disable no_unnamed_parameters
@main
@objc class AppDelegate: FlutterAppDelegate {
    override func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        return super.application(application, didFinishLaunchingWithOptions: launchOptions)
    }
}

/// Flutter calls this once it has created the engine, which is when the
/// app's plugins and platform channels can be registered.
extension AppDelegate: FlutterImplicitEngineDelegate {
    // `nonisolated` because AppDelegate is main-actor isolated (it's a
    // UIApplicationDelegate), but Flutter declares this protocol without any
    // actor isolation, so a main-actor method can't satisfy it. Nothing here
    // touches main-actor state: it only registers with the engine.
    nonisolated func didInitializeImplicitFlutterEngine(
        _ engineBridge: FlutterImplicitEngineBridge
    ) {
        // The app's only error tracker: everything that reports errors gets
        // this one.
        let tracker = OSLogTracker()
        // Before registering any plugin, so the folder is out of backups
        // before the Dart side can ask path_provider where the database
        // goes.
        DatabaseFolder.prepare(tracker: tracker)
        GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
        let messenger = engineBridge.applicationRegistrar.messenger()
        // The channels keep these for as long as the engine runs.
        ScanForHeartRateStrapsStreamHandler.register(
            with: messenger,
            streamHandler: BleStrapScanner(tracker: tracker)
        )
        let strapLink = BleStrapLink(tracker: tracker)
        StrapEventsStreamHandler.register(with: messenger, streamHandler: strapLink)
        BleConnectionApiSetup.setUp(binaryMessenger: messenger, api: strapLink)
        AppSettingsApiSetup.setUp(binaryMessenger: messenger, api: AppSettingsOpener())
        DeviceStorageApiSetup.setUp(
            binaryMessenger: messenger,
            api: FreeSpaceReader(tracker: tracker)
        )
        let watchLink = WatchLink(tracker: tracker)
        WatchSessionApiSetup.setUp(binaryMessenger: messenger, api: watchLink)
        #if DEMO_DATA
        // Debug and profile builds only: labels demo data on the watch.
        DemoWatchApiSetup.setUp(binaryMessenger: messenger, api: watchLink)
        #endif
    }
}

// swiftlint:enable no_unnamed_parameters
