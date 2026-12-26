import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  /// Files opened from Mail or Files before the app was ready.
  private var waiting: [String] = []
  private var ready = false
  private var channel: FlutterMethodChannel?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    guard let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "IngUnSystem") else { return }
    let c = FlutterMethodChannel(name: "ingun/system", binaryMessenger: registrar.messenger())
    c.setMethodCallHandler { [weak self] call, result in
      guard call.method == "opened", let self else { return result(FlutterMethodNotImplemented) }
      self.ready = true
      result(self.waiting)
      self.waiting = []
    }
    channel = c
  }

  /// Copies the files, since access to them ends with this call.
  func receive(_ urls: [URL]) {
    let fm = FileManager.default
    let paths: [String] = urls.filter(\.isFileURL).compactMap { url in
      let scoped = url.startAccessingSecurityScopedResource()
      defer { if scoped { url.stopAccessingSecurityScopedResource() } }
      let dir = fm.temporaryDirectory.appendingPathComponent("opened-" + UUID().uuidString)
      let to = dir.appendingPathComponent(url.lastPathComponent)
      do {
        try fm.createDirectory(at: dir, withIntermediateDirectories: true)
        try fm.copyItem(at: url, to: to)
        return to.path
      } catch { return nil }
    }
    if ready { channel?.invokeMethod("opened", arguments: paths) } else { waiting += paths }
  }
}
