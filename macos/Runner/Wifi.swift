import CoreLocation
import CoreWLAN

/// The name of the Wi-Fi network in use. macOS gives it only to apps allowed
/// to know the location, so the first read asks for that.
final class Wifi {
  private let location = CLLocationManager()

  /// Nil when not on Wi-Fi, or until the user allows location.
  func name() -> String? {
    if location.authorizationStatus == .notDetermined {
      location.requestWhenInUseAuthorization()
    }
    return CWWiFiClient.shared().interface()?.ssid()
  }
}
