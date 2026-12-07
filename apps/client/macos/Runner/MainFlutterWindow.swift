import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow, NSWindowDelegate {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = NSRect(x: 0, y: 0, width: 1280, height: 800)
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)
    self.minSize = NSSize(width: 900, height: 600)
    self.title = "青鸾"
    self.center()

    RegisterGeneratedPlugins(registry: flutterViewController)

    super.awakeFromNib()
    self.delegate = self
  }

  func windowShouldClose(_ sender: NSWindow) -> Bool {
    // Request app exit before hiding the window so Flutter can ask for confirmation.
    NSApp.terminate(sender)
    return false
  }
}
