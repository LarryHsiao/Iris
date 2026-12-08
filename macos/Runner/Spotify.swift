import Cocoa
import FlutterMacOS

/// Answers the track half of the "iris/native" channel
/// (lib/platform/native_bridge.dart) by asking Spotify over AppleScript.
/// Audio and the key counter are not ported: those calls read as unanswered.
final class Spotify {
  private static let bundleId = "com.spotify.client"
  /// ASCII unit separator: unlike "|", it cannot appear in a title.
  private static let separator = "\u{1F}"
  private static let fieldCount = 7
  /// Spotify reports a track's duration in milliseconds.
  private static let millisecondsPerSecond = 1000.0
  private static let coverTimeout: TimeInterval = 5
  private static let trackScript = """
    tell application "Spotify"
      if it is running then
        try
          set t to current track
          set art to ""
          try
            set art to artwork url of t
          end try
          set d to character id 31
          return (id of t) & d & (name of t) & d & (artist of t) & d & (player position as text) & d & (duration of t as text) & d & art & d & (player state as text)
        end try
      end if
      return ""
    end tell
    """
  private static let playPauseScript = """
    tell application "Spotify"
      if it is running then playpause
    end tell
    """

  /// One script at a time: each launches a process and may wait on Spotify.
  private let queue = DispatchQueue(label: "iris.spotify", qos: .utility)
  /// The last cover asked for; nil bytes when its download failed.
  private var artwork: (url: String, bytes: Data?)?

  func listen(on messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "iris/native", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      guard let spotify = self else { return result(FlutterMethodNotImplemented) }
      switch call.method {
      case "track": spotify.answer(result) { spotify.track() }
      case "playPause": spotify.answer(result) { spotify.playPause() }
      default: result(FlutterMethodNotImplemented)
      }
    }
  }

  private func answer(_ result: @escaping FlutterResult, with work: @escaping () -> Any?) {
    queue.async {
      let value = work()
      DispatchQueue.main.async { result(value) }
    }
  }

  private var isRunning: Bool {
    !NSRunningApplication.runningApplications(withBundleIdentifier: Self.bundleId).isEmpty
  }

  private func playPause() -> Any? {
    if isRunning { _ = Self.run(Self.playPauseScript) }
    return nil
  }

  /// The map lib/platform/native_bridge.dart decodes; nil with no track.
  private func track() -> Any? {
    guard isRunning, let output = Self.run(Self.trackScript) else { return nil }
    let fields = output.components(separatedBy: Self.separator)
    guard fields.count == Self.fieldCount, let position = Self.number(fields[3]) else {
      return nil
    }
    let duration = (Self.number(fields[4]) ?? 0) / Self.millisecondsPerSecond
    var map: [String: Any] = [
      "id": fields[0],
      "title": fields[1],
      "artist": fields[2],
      "position": position,
      "duration": duration,
      "isPlaying": fields[6] == "playing",
    ]
    if let bytes = cover(at: fields[5]) {
      map["artwork"] = FlutterStandardTypedData(bytes: bytes)
    }
    return map
  }

  /// AppleScript writes numbers in the user's locale, so "12,5" is 12.5.
  private static func number(_ text: String) -> Double? {
    Double(text.replacingOccurrences(of: ",", with: "."))
  }

  /// Asked for once per cover, failed or not: a retry on every poll would
  /// hold up the track behind a download that keeps timing out.
  private func cover(at address: String) -> Data? {
    if let artwork, artwork.url == address { return artwork.bytes }
    let bytes = URL(string: address).flatMap(Self.download)
    artwork = (address, bytes)
    return bytes
  }

  private static func download(_ url: URL) -> Data? {
    var bytes: Data?
    let done = DispatchSemaphore(value: 0)
    let request = URLRequest(url: url, timeoutInterval: coverTimeout)
    URLSession.shared.dataTask(with: request) { data, _, _ in
      bytes = data
      done.signal()
    }.resume()
    done.wait()
    return bytes
  }

  private static func run(_ source: String) -> String? {
    let task = Process()
    task.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
    task.arguments = ["-e", source]
    let pipe = Pipe()
    task.standardOutput = pipe
    task.standardError = FileHandle.nullDevice
    let output = pipe.fileHandleForReading
    defer { try? output.close() }
    guard (try? task.run()) != nil else { return nil }
    let data = output.readDataToEndOfFile()
    task.waitUntilExit()
    let text = String(data: data, encoding: .utf8)?
      .trimmingCharacters(in: .newlines)
    return text?.isEmpty == false ? text : nil
  }
}
