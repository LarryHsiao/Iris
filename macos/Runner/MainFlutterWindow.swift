import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  private let vitals = Vitals()
  private let native = NativeChannel()
  private let wifi = Wifi()
  private let notifications = Notifications()
  private var chimes: [NSSound] = []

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
    native.listen(on: flutterViewController.engine.binaryMessenger)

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

  /// The chime the Swift app rings by default. Kept in [chimes] while it
  /// plays: a sound nothing holds may be freed before it is heard.
  private func playAlert() {
    chimes.removeAll { !$0.isPlaying }
    guard let chime = NSSound(contentsOfFile: "/System/Library/Sounds/Funk.aiff", byReference: true)
    else { return }
    chimes.append(chime)
    chime.play()
  }

  /// Brings forward the running app with this name or executable name.
  private static func activate(_ name: String?) {
    guard let target = name?.lowercased() else { return }
    NSWorkspace.shared.runningApplications.first {
      $0.localizedName?.lowercased() == target
        || $0.executableURL?.lastPathComponent.lowercased() == target
    }?.activate(options: [])
  }

  /// The bar shows on every desktop, and over other apps' fullscreen spaces
  /// (where Dart hides it again when the user asks for that).
  private func followEverySpace() {
    collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary]
  }

  /// Dart drives this window through its address, rings the alert, posts
  /// notifications and brings a call's app forward (lib/macos/mac_host.dart),
  /// and asks about fullscreen apps (lib/macos/mac_fullscreen.dart).
  private func answerWindowCalls(_ controller: FlutterViewController) {
    let channel = FlutterMethodChannel(
      name: "iris/window",
      binaryMessenger: controller.engine.binaryMessenger)
    channel.setMethodCallHandler { [weak self] call, result in
      guard let window = self else { return result(FlutterMethodNotImplemented) }
      window.answer(call, result)
    }
  }

  private func answer(_ call: FlutterMethodCall, _ result: FlutterResult) {
    switch call.method {
    case "handle":
      handOver()
      result(Int(bitPattern: Unmanaged.passUnretained(self).toOpaque()))
    case "fullscreen": result(Fullscreen.frontmostAppCoversScreen())
    case "wifi": result(wifi.name())
    case "alert":
      playAlert()
      result(nil)
    case "allowNotifications":
      notifications.requestPermission()
      result(nil)
    case "notify":
      result(
        notifications.post(call.arguments)
          ? nil : FlutterError(code: "arguments", message: "No title and body", details: nil))
    case "activate":
      Self.activate(call.arguments as? String)
      result(nil)
    default: result(FlutterMethodNotImplemented)
    }
  }
}
