import Cocoa
import FlutterMacOS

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
      guard call.method == "opened", let self else { return result(FlutterMethodNotImplemented) }
      self.ready = true
      result(self.waiting)
      self.waiting = []
    }
    channel = c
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
