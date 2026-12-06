import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ bridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: bridge.pluginRegistry)
    let channel = FlutterMethodChannel(name: "kz.evently/device", binaryMessenger: bridge.applicationRegistrar.messenger())
    channel.setMethodCallHandler { call, result in
      guard call.method == "batteryLevel" else { result(FlutterMethodNotImplemented); return }
      UIDevice.current.isBatteryMonitoringEnabled = true
      let value = UIDevice.current.batteryLevel
      if value < 0 { result(FlutterError(code: "UNAVAILABLE", message: "Battery unavailable", details: nil)) }
      else { result(Int(value * 100)) }
    }
  }
}
