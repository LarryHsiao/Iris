#ifndef RUNNER_LOOPBACK_CAPTURE_H_
#define RUNNER_LOOPBACK_CAPTURE_H_

#include <windows.h>

#include <functional>
#include <optional>
#include <thread>
#include <vector>

#include "mono_ring.h"

class CaptureSession;

struct AudioSnapshot {
  int sample_rate = 0;
  std::vector<float> samples;
};

// Captures what the default render device plays, mixed to mono, on its own
// thread. Reopens the stream when the default device changes or vanishes.
class LoopbackCapture {
 public:
  using OpenedCallback = std::function<void(bool opened)>;

  LoopbackCapture();
  ~LoopbackCapture();

  LoopbackCapture(const LoopbackCapture&) = delete;
  LoopbackCapture& operator=(const LoopbackCapture&) = delete;

  // |opened| fires once, on the capture thread, after the first attempt to
  // open the device. Starting while running reports true at once.
  void Start(OpenedCallback opened);
  void Stop();

  // The newest samples, or nullopt when capture is not running.
  std::optional<AudioSnapshot> Latest() const;

 private:
  void Run(OpenedCallback opened);
  void Pump(CaptureSession& session);
  bool WaitForStop(DWORD milliseconds) const;

  HANDLE stop_event_ = nullptr;
  std::thread thread_;
  MonoRing ring_;
};

#endif  // RUNNER_LOOPBACK_CAPTURE_H_
