#ifndef RUNNER_MONO_RING_H_
#define RUNNER_MONO_RING_H_

#include <chrono>
#include <cstddef>
#include <mutex>
#include <vector>

// The most recent mono samples, written by the capture thread and read by
// the platform thread.
class MonoRing {
 public:
  explicit MonoRing(size_t capacity);

  void Reset(int sample_rate);
  void Push(const std::vector<float>& samples);

  int sample_rate() const;

  // Up to |count| newest samples, oldest first; empty when nothing was
  // written within |fresh_for|.
  std::vector<float> Latest(size_t count,
                            std::chrono::milliseconds fresh_for) const;

 private:
  using Clock = std::chrono::steady_clock;

  mutable std::mutex mutex_;
  std::vector<float> buffer_;
  size_t next_ = 0;
  size_t filled_ = 0;
  int sample_rate_ = 0;
  Clock::time_point written_at_{};
};

#endif  // RUNNER_MONO_RING_H_
