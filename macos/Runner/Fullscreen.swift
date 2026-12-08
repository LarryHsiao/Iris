import Cocoa

enum Fullscreen {
  /// Slack for a window a point short of the screen's size.
  private static let tolerance: CGFloat = 1

  /// Whether the frontmost app has an ordinary window as large as a screen.
  /// Iris itself never counts: its settings panel is smaller than any screen.
  static func frontmostAppCoversScreen() -> Bool {
    guard let front = NSWorkspace.shared.frontmostApplication?.processIdentifier,
      let windows = CGWindowListCopyWindowInfo(
        [.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]]
    else { return false }
    let screens = NSScreen.screens.map(\.frame.size)
    return windows.contains { window in
      guard window[kCGWindowOwnerPID as String] as? pid_t == front,
        window[kCGWindowLayer as String] as? Int == 0,
        let bounds = window[kCGWindowBounds as String] as? [String: CGFloat],
        let width = bounds["Width"], let height = bounds["Height"]
      else { return false }
      return screens.contains {
        width >= $0.width - tolerance && height >= $0.height - tolerance
      }
    }
  }
}
