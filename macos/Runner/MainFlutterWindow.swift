import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    self.contentViewController = flutterViewController
    self.setContentSize(NSSize(width: 1240, height: 800))
    self.minSize = NSSize(width: 420, height: 560)
    self.center()

    RegisterGeneratedPlugins(registry: flutterViewController)
    (NSApp.delegate as? AppDelegate)?.connect(flutterViewController.engine.binaryMessenger)

    super.awakeFromNib()
  }
}
