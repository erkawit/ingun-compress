import Cocoa
import FlutterMacOS
import UniformTypeIdentifiers

@main
class AppDelegate: FlutterAppDelegate {
  /// Files opened from Finder or Mail before the app was ready.
  private var waiting: [String] = []
  private var ready = false
  private var channel: FlutterMethodChannel?

  func connect(_ messenger: FlutterBinaryMessenger) {
    let c = FlutterMethodChannel(name: "ingun/system", binaryMessenger: messenger)
    c.setMethodCallHandler { [weak self] call, result in
      if call.method == "theme" {
        // The title bar follows the app; nil follows the system.
        let names: [String: NSAppearance.Name] = ["dark": .darkAqua, "light": .aqua]
        NSApp.appearance = (call.arguments as? String).flatMap { names[$0] }.flatMap { NSAppearance(named: $0) }
        return result(nil)
      }
      if call.method == "defaults", let types = call.arguments as? [String] {
        return result(Dictionary(uniqueKeysWithValues: types.map { ($0, Self.opener($0)) }))
      }
      if call.method == "hasExplorer" { return result(Self.explorer != nil) }
      if call.method == "showInExplorer", let folder = call.arguments as? String {
        guard let app = Self.explorer else { return result(FlutterError(code: "io", message: nil, details: nil)) }
        return NSWorkspace.shared.open([URL(fileURLWithPath: folder)], withApplicationAt: app, configuration: .init()) { _, error in
          DispatchQueue.main.async { result(error.map { FlutterError(code: "io", message: $0.localizedDescription, details: nil) }) }
        }
      }
      if call.method == "setDefaults", let types = call.arguments as? [String] {
        let path = Bundle.main.bundlePath
        // The system would remember a place that is gone after the disk image closes.
        if path.hasPrefix("/Volumes/") || path.contains("/AppTranslocation/") {
          return result(FlutterError(code: "move", message: path, details: nil))
        }
        return Self.setDefaults(types[...], result)
      }
      guard call.method == "opened", let self else { return result(FlutterMethodNotImplemented) }
      self.ready = true
      result(self.waiting)
      self.waiting = []
    }
    channel = c
  }

  /// Where IngUn Explorer is, the file manager beside this app.
  private static var explorer: URL? { NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.ingun.explorer") }

  /// Whether this app, another one, or none opens such files.
  private static func opener(_ ext: String) -> String {
    guard let type = UTType(filenameExtension: ext), let app = NSWorkspace.shared.urlForApplication(toOpen: type) else { return "none" }
    return Bundle(url: app)?.bundleIdentifier == Bundle.main.bundleIdentifier ? "us" : "other"
  }

  /// One type after another, since newer systems ask about each. Stops at the first refusal.
  private static func setDefaults(_ types: ArraySlice<String>, _ result: @escaping FlutterResult) {
    guard let ext = types.first else { return result(nil) }
    guard let type = UTType(filenameExtension: ext) else { return setDefaults(types.dropFirst(), result) }
    NSWorkspace.shared.setDefaultApplication(at: Bundle.main.bundleURL, toOpen: type) { error in
      DispatchQueue.main.async {
        if let error { return result(FlutterError(code: "io", message: error.localizedDescription, details: nil)) }
        setDefaults(types.dropFirst(), result)
      }
    }
  }

  override func application(_ application: NSApplication, open urls: [URL]) {
    let paths = urls.filter(\.isFileURL).map(\.path)
    if ready { channel?.invokeMethod("opened", arguments: paths) } else { waiting += paths }
  }

  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    return true
  }

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }
}
