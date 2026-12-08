import Cocoa
import FlutterMacOS

/// Answers the "iris/native" channel (lib/platform/native_bridge.dart).
/// Audio capture is not ported: those calls read as unanswered.
final class NativeChannel {
  private let spotify = Spotify()

  func listen(on messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "iris/native", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      guard let native = self else { return result(FlutterMethodNotImplemented) }
      switch call.method {
      case "track": native.spotify.track(result)
      case "playPause": native.spotify.playPause(result)
      // Nothing to install: the system keeps the count whether or not it is read.
      case "startKeyCounter": result(true)
      case "stopKeyCounter": result(nil)
      case "keyCount": result(KeyCounter.total())
      default: result(FlutterMethodNotImplemented)
      }
    }
  }
}

enum KeyCounter {
  /// Key presses in this login session. A bare total: which keys is not known
  /// here, and reading it needs no permission.
  static func total() -> Int {
    Int(CGEventSource.counterForEventType(.combinedSessionState, eventType: .keyDown))
  }
}
