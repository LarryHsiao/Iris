import Cocoa
import FlutterMacOS

/// Answers the "iris/native" channel (lib/platform/native_bridge.dart).
final class NativeChannel {
  private let spotify = Spotify()
  /// Nil before macOS 13, which cannot capture the audio output.
  private let audio: AnyObject? = {
    if #available(macOS 13.0, *) { return MainActor.assumeIsolated { Audio() } }
    return nil
  }()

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
      default: native.answerAudio(call.method, result)
      }
    }
  }

  private func answerAudio(_ method: String, _ result: @escaping FlutterResult) {
    guard #available(macOS 13.0, *), let audio = audio as? Audio else {
      return result(FlutterMethodNotImplemented)
    }
    switch method {
    case "startAudio": Task { @MainActor in result(await audio.start()) }
    case "stopAudio":
      Task { @MainActor in
        await audio.stop()
        result(nil)
      }
    case "readAudio": result(MainActor.assumeIsolated { audio.reading() })
    default: result(FlutterMethodNotImplemented)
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
