import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  private let vitals = Vitals()
  private let spotify = Spotify()

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)
    makeTransparent(flutterViewController)
    concealUntilClaimed()
    followEverySpace()
    answerWindowCalls(flutterViewController)
    vitals.listen(on: flutterViewController.engine.binaryMessenger)
    spotify.listen(on: flutterViewController.engine.binaryMessenger)

    super.awakeFromNib()
  }

  private func makeTransparent(_ controller: FlutterViewController) {
    controller.backgroundColor = .clear
    isOpaque = false
    backgroundColor = .clear
  }

  /// The engine starts only when the window appears, so the window cannot
  /// begin hidden. It begins unseen instead, until Dart claims it.
  private func concealUntilClaimed() {
    alphaValue = 0
    ignoresMouseEvents = true
  }

  /// Hidden for real, so Dart sizes and places it before anyone sees it.
  private func handOver() {
    orderOut(nil)
    alphaValue = 1
    ignoresMouseEvents = false
  }

  /// The bar shows on every desktop, and over other apps' fullscreen spaces
  /// (where Dart hides it again when the user asks for that).
  private func followEverySpace() {
    collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary]
  }

  /// Dart drives this window through its address (lib/macos/mac_host.dart) and
  /// asks about fullscreen apps (lib/macos/mac_fullscreen.dart).
  private func answerWindowCalls(_ controller: FlutterViewController) {
    let channel = FlutterMethodChannel(
      name: "iris/window",
      binaryMessenger: controller.engine.binaryMessenger)
    channel.setMethodCallHandler { [weak self] call, result in
      guard let window = self else { return result(FlutterMethodNotImplemented) }
      switch call.method {
      case "handle":
        window.handOver()
        result(Int(bitPattern: Unmanaged.passUnretained(window).toOpaque()))
      case "fullscreen": result(Fullscreen.frontmostAppCoversScreen())
      default: result(FlutterMethodNotImplemented)
      }
    }
  }
}
