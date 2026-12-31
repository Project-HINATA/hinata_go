import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  /// The app's one Flutter engine. Only `startFlutter()` may touch it first.
  private(set) lazy var flutterEngine = FlutterEngine(name: "dev.hinata.go.main")
  lazy var nativeShellBridge = NativeShellBridge(messenger: flutterEngine.binaryMessenger)
  lazy var deviceOrientationBridge = DeviceOrientationBridge(
    messenger: flutterEngine.binaryMessenger
  )
  lazy var driverKitBridge = HinataDriverKitBridge(
    messenger: flutterEngine.binaryMessenger
  )
  private var isFlutterStarted = false

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // The Flutter engine must not be created here; see `startFlutter()`.
    PrismURLBridge.shared.attach()
    StoreVisitLiveActivityManager.shared.startGlobalActivityTracking()
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  /// Creates and runs the Flutter engine, once a window scene is connecting.
  ///
  /// Creating it in `didFinishLaunching` leaves Flutter black on an unfolded
  /// iPhone Duo. The engine's display link starts out bound to the outer
  /// display and is put on a run loop only later. UIKit moves the app's links
  /// to the inner display in between, just before the scene connects, and
  /// skips links not on a run loop yet. That link then never fires, so no
  /// frame is drawn until the app goes through the background.
  /// https://github.com/flutter/flutter/issues/195401
  func startFlutter() {
    guard !isFlutterStarted else { return }
    isFlutterStarted = true
    flutterEngine.run(withEntrypoint: "nativeMain")
    GeneratedPluginRegistrant.register(with: flutterEngine)
    _ = nativeShellBridge
    _ = deviceOrientationBridge
    _ = driverKitBridge
  }
}
