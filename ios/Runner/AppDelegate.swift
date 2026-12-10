import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {

    override func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions:
            [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {

        let result = super.application(
            application,
            didFinishLaunchingWithOptions: launchOptions
        )

        print("🐻 AppDelegate: registering for remote notifications")

        DispatchQueue.main.async {
            application.registerForRemoteNotifications()
        }

        return result
    }

    override func application(
        _ application: UIApplication,
        didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
    ) {
        print("🐻 APNs REGISTERED")

        super.application(
            application,
            didRegisterForRemoteNotificationsWithDeviceToken: deviceToken
        )
    }

    override func application(
        _ application: UIApplication,
        didFailToRegisterForRemoteNotificationsWithError error: Error
    ) {
        print("❌ APNs REGISTRATION FAILED: \(error.localizedDescription)")

        super.application(
            application,
            didFailToRegisterForRemoteNotificationsWithError: error
        )
    }

    func didInitializeImplicitFlutterEngine(
        _ engineBridge: FlutterImplicitEngineBridge
    ) {
        GeneratedPluginRegistrant.register(
            with: engineBridge.pluginRegistry
        )

        if let registrar = engineBridge.pluginRegistry.registrar(
            forPlugin: "BearCordLiveActivityPlugin"
        ) {
            BearCordLiveActivityPlugin.register(
                with: registrar
            )
        }
    }
}
