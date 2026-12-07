#include "loopback_capture.h"

#include <chrono>
#include <utility>

#include "capture_session.h"
#include "com_scope.h"

namespace {

constexpr size_t kMaxSamples = 2048;
constexpr DWORD kPollMs = 10;
constexpr DWORD kRetryMs = 1000;
constexpr int kPollsPerDeviceCheck = 100;  // about once a second
// Loopback delivers no packets while nothing plays; older data is silence.
constexpr std::chrono::milliseconds kFreshFor{250};

}  // namespace

LoopbackCapture::LoopbackCapture()
    : stop_event_(::CreateEventW(nullptr, TRUE, FALSE, nullptr)),
      ring_(kMaxSamples) {}

LoopbackCapture::~LoopbackCapture() {
  Stop();
  if (stop_event_) {
    ::CloseHandle(stop_event_);
  }
}

void LoopbackCapture::Start(OpenedCallback opened) {
  if (thread_.joinable()) {
    opened(true);
    return;
  }
  if (!stop_event_) {
    opened(false);
    return;
  }
  ::ResetEvent(stop_event_);
  thread_ = std::thread([this, opened = std::move(opened)] { Run(opened); });
}

void LoopbackCapture::Stop() {
  if (!thread_.joinable()) {
    return;
  }
  ::SetEvent(stop_event_);
  thread_.join();
  ring_.Reset(0);
}

std::optional<AudioSnapshot> LoopbackCapture::Latest() const {
  if (!thread_.joinable()) {
    return std::nullopt;
  }
  AudioSnapshot snapshot;
  snapshot.sample_rate = ring_.sample_rate();
  snapshot.samples = ring_.Latest(kMaxSamples, kFreshFor);
  return snapshot;
}

bool LoopbackCapture::WaitForStop(DWORD milliseconds) const {
  return ::WaitForSingleObject(stop_event_, milliseconds) == WAIT_OBJECT_0;
}

void LoopbackCapture::Run(OpenedCallback opened) {
  ComScope com(COINIT_MULTITHREADED);
  bool first = true;
  do {
    CaptureSession session;
    const bool ok = SUCCEEDED(com.result()) && SUCCEEDED(session.Open());
    if (first) {
      opened(ok);
      first = false;
    }
    if (!ok) {
      ring_.Reset(0);
      continue;  // retry after kRetryMs, below
    }
    ring_.Reset(session.sample_rate());
    Pump(session);
  } while (!WaitForStop(kRetryMs));
}

void LoopbackCapture::Pump(CaptureSession& session) {
  std::vector<float> mono;
  for (int poll = 1; !WaitForStop(kPollMs); ++poll) {
    mono.clear();
    if (FAILED(session.Drain(mono))) {
      return;
    }
    ring_.Push(mono);
    if (poll % kPollsPerDeviceCheck == 0 && session.DefaultDeviceChanged()) {
      return;
    }
  }
}
