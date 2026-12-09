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

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    // `raqim/app_icon` mirrors the Android channel so Dart can switch the
    // launcher icon for the signed-in mosque and fall back when logged out.
    // `registrarForPlugin:` is nullable in the Flutter plugin registry API.
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "AppIconBridge") {
      AppIconPlugin.register(with: registrar)
    }
  }
}

/// Switches the iOS app icon between the mosque variants.
///
/// The alternate icons come from the asset catalog (`AppIcon-ABY`,
/// `AppIcon-RAZI`) and are declared under `CFBundleAlternateIcons` in
/// `Info.plist`, which is what `UIApplication.setAlternateIconName(_:)` looks
/// up. iOS shows a one-time system confirmation alert the first time the icon
/// changes, and the bundle display name cannot change with the icon on iOS.
final class AppIconPlugin: NSObject, FlutterPlugin {
  private static let channelName = "raqim/app_icon"

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: channelName,
      binaryMessenger: registrar.messenger()
    )
    registrar.addMethodCallDelegate(AppIconPlugin(), channel: channel)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "setIcon":
      setIcon(arguments: call.arguments, result: result)
    case "getIcon":
      result(UIApplication.shared.alternateIconName ?? "default")
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func setIcon(arguments: Any?, result: @escaping FlutterResult) {
    let payload = arguments as? [String: Any]
    let requested = payload?["iosIcon"] as? String
    let iconName: String? = (requested == nil || requested == "default") ? nil : requested

    // The icon change starts on the main thread; the completion handler runs on
    // a UIKit-provided queue, not necessarily the main one.
    DispatchQueue.main.async {
      guard UIApplication.shared.supportsAlternateIcons else {
        result(false)
        return
      }
      UIApplication.shared.setAlternateIconName(iconName) { error in
        if let error = error {
          result(
            FlutterError(
              code: "icon_failed",
              message: error.localizedDescription,
              details: nil
            )
          )
        } else {
          result(true)
        }
      }
    }
  }
}
