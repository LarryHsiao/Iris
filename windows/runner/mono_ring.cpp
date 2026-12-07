#include "mono_ring.h"

#include <algorithm>

MonoRing::MonoRing(size_t capacity) : buffer_(capacity, 0.0f) {}

void MonoRing::Reset(int sample_rate) {
  std::lock_guard<std::mutex> lock(mutex_);
  next_ = 0;
  filled_ = 0;
  sample_rate_ = sample_rate;
  written_at_ = Clock::time_point{};
}

void MonoRing::Push(const std::vector<float>& samples) {
  if (samples.empty() || buffer_.empty()) {
    return;
  }
  std::lock_guard<std::mutex> lock(mutex_);
  for (const float sample : samples) {
    buffer_[next_] = sample;
    next_ = (next_ + 1) % buffer_.size();
  }
  filled_ = std::min(buffer_.size(), filled_ + samples.size());
  written_at_ = Clock::now();
}

int MonoRing::sample_rate() const {
  std::lock_guard<std::mutex> lock(mutex_);
  return sample_rate_;
}

std::vector<float> MonoRing::Latest(
    size_t count, std::chrono::milliseconds fresh_for) const {
  std::lock_guard<std::mutex> lock(mutex_);
  if (filled_ == 0 || Clock::now() - written_at_ > fresh_for) {
    return {};
  }
  const size_t take = std::min(count, filled_);
  std::vector<float> out;
  out.reserve(take);
  const size_t size = buffer_.size();
  size_t index = (next_ + size - take) % size;
  for (size_t i = 0; i < take; ++i) {
    out.push_back(buffer_[index]);
    index = (index + 1) % size;
  }
  return out;
}
