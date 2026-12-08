import AVFoundation
import FlutterMacOS
import ScreenCaptureKit

/// The system's audio output, kept as the newest mono samples for
/// lib/platform/native_bridge.dart to read. macOS offers the output only
/// through screen capture, so the first start asks for Screen Recording
/// access; capture begins on the launch after the user allows it.
@available(macOS 13.0, *)
@MainActor
final class Audio {
  private static let sampleRate = 48_000

  private let samples = NewestSamples()
  private lazy var tap = StreamTap(samples: samples) { [weak self] stopped in
    Task { @MainActor in self?.forget(stopped) }
  }
  private var stream: SCStream?
  /// Counts starts and stops, so a start that was overtaken while it waited
  /// can tell and close what it opened.
  private var generation = 0

  /// True when capture is running; false when access is missing or it failed.
  func start() async -> Bool {
    if stream != nil { return true }
    guard CGPreflightScreenCaptureAccess() else {
      CGRequestScreenCaptureAccess()
      return false
    }
    generation += 1
    let mine = generation
    guard let opened = try? await open() else { return false }
    guard mine == generation, stream == nil else {
      try? await opened.stopCapture()
      return stream != nil
    }
    stream = opened
    return true
  }

  func stop() async {
    generation += 1
    let closing = stream
    stream = nil
    samples.clear()
    try? await closing?.stopCapture()
  }

  /// Nil when capture is not running; no samples when the output is silent.
  func reading() -> [String: Any]? {
    guard stream != nil else { return nil }
    let fresh = samples.fresh().map(Double.init)
    let bytes = fresh.withUnsafeBufferPointer { Data(buffer: $0) }
    return ["sampleRate": Self.sampleRate, "samples": FlutterStandardTypedData(float64: bytes)]
  }

  /// The system ended [stopped] (a display change, access taken away).
  private func forget(_ stopped: SCStream) {
    guard stream === stopped else { return }
    stream = nil
    samples.clear()
  }

  private func open() async throws -> SCStream {
    let content = try await SCShareableContent.excludingDesktopWindows(
      true, onScreenWindowsOnly: true)
    guard let display = content.displays.first else { throw CocoaError(.featureUnsupported) }
    let opened = SCStream(
      filter: SCContentFilter(display: display, excludingWindows: []),
      configuration: Self.audioOnly(), delegate: tap)
    try opened.addStreamOutput(tap, type: .audio, sampleHandlerQueue: tap.queue)
    // Unused, but without a taker the system logs every frame as dropped.
    try opened.addStreamOutput(tap, type: .screen, sampleHandlerQueue: tap.queue)
    try await opened.startCapture()
    return opened
  }

  /// Audio is the point; the picture is kept as small and slow as allowed.
  private static func audioOnly() -> SCStreamConfiguration {
    let configuration = SCStreamConfiguration()
    configuration.capturesAudio = true
    configuration.excludesCurrentProcessAudio = true
    configuration.sampleRate = sampleRate
    configuration.channelCount = 2
    configuration.width = 2
    configuration.height = 2
    configuration.showsCursor = false
    configuration.minimumFrameInterval = CMTime(value: 1, timescale: 1)
    return configuration
  }
}

/// Receives the stream's buffers on its own queue and reports its end.
@available(macOS 13.0, *)
private final class StreamTap: NSObject, SCStreamOutput, SCStreamDelegate {
  let queue = DispatchQueue(label: "iris.audio", qos: .userInitiated)
  private let samples: NewestSamples
  private let onStop: (SCStream) -> Void

  init(samples: NewestSamples, onStop: @escaping (SCStream) -> Void) {
    self.samples = samples
    self.onStop = onStop
  }

  func stream(
    _ stream: SCStream, didOutputSampleBuffer buffer: CMSampleBuffer,
    of type: SCStreamOutputType
  ) {
    guard type == .audio, let mono = Self.mono(from: buffer) else { return }
    samples.append(mono)
  }

  func stream(_ stream: SCStream, didStopWithError error: Error) {
    onStop(stream)
  }

  /// Every channel averaged into one, whether the buffers hold one channel
  /// each or several interleaved. Screen capture delivers 32-bit floats.
  private static func mono(from buffer: CMSampleBuffer) -> [Float]? {
    try? buffer.withAudioBufferList { list, _ in
      var sum: [Float] = []
      var channelCount = 0
      for part in list {
        let channels = max(1, Int(part.mNumberChannels))
        let values = UnsafeBufferPointer<Float>(part)
        let frames = values.count / channels
        if sum.isEmpty { sum = [Float](repeating: 0, count: frames) }
        for frame in 0..<min(frames, sum.count) {
          for channel in 0..<channels { sum[frame] += values[frame * channels + channel] }
        }
        channelCount += channels
      }
      guard channelCount > 0, !sum.isEmpty else { return nil }
      return sum.map { $0 / Float(channelCount) }
    }
  }
}

/// The newest samples, written on the capture queue and read on the main one.
private final class NewestSamples: @unchecked Sendable {
  /// As many samples as the Dart side reads at once.
  private static let capacity = 2048
  /// Samples older than this are an echo of sound that has stopped.
  private static let freshFor: TimeInterval = 0.25

  private let lock = NSLock()
  private var newest: [Float] = []
  private var writtenAt = Date.distantPast

  func append(_ more: [Float]) {
    lock.withLock {
      newest.append(contentsOf: more)
      if newest.count > Self.capacity { newest.removeFirst(newest.count - Self.capacity) }
      writtenAt = Date()
    }
  }

  func clear() {
    lock.withLock { newest.removeAll() }
  }

  /// Empty when nothing arrived lately: the output is silent.
  func fresh() -> [Float] {
    lock.withLock { Date().timeIntervalSince(writtenAt) < Self.freshFor ? newest : [] }
  }
}
