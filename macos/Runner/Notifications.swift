import Foundation
import UserNotifications

/// The system notifications Dart asks for (lib/macos/mac_host.dart).
final class Notifications: NSObject, UNUserNotificationCenterDelegate {
  override init() {
    super.init()
    UNUserNotificationCenter.current().delegate = self
  }

  /// macOS asks the user the first time only.
  func requestPermission() {
    UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, error in
      if let error { NSLog("Iris: notification permission: %@", error.localizedDescription) }
    }
  }

  /// Takes the arguments of the "notify" call; false when they are not there.
  func post(_ arguments: Any?) -> Bool {
    guard let texts = arguments as? [String: String], let title = texts["title"],
      let body = texts["body"]
    else { return false }
    let content = UNMutableNotificationContent()
    content.title = title
    content.body = body
    content.sound = .default
    let request = UNNotificationRequest(
      identifier: UUID().uuidString, content: content, trigger: nil)
    UNUserNotificationCenter.current().add(request) { error in
      if let error { NSLog("Iris: notification: %@", error.localizedDescription) }
    }
    return true
  }

  /// Shown even when Iris itself is the active app, as with Settings open.
  func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    completionHandler([.banner, .list, .sound])
  }
}
