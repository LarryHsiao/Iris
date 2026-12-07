#ifndef RUNNER_TRACK_CLOCK_H_
#define RUNNER_TRACK_CLOCK_H_

#include <algorithm>
#include <cstdint>

// The media session reports position as of LastUpdatedTime, not now. These
// are Windows FILETIME ticks (100 ns since 1601); a zero tick means the
// player never stamped it, so no time is added.
inline double ExtrapolatedPosition(double position_seconds,
                                   double duration_seconds, bool playing,
                                   int64_t updated_ticks, int64_t now_ticks) {
  constexpr double kTicksPerSecond = 10'000'000.0;
  double position = position_seconds;
  if (playing && updated_ticks > 0 && now_ticks > updated_ticks) {
    position += static_cast<double>(now_ticks - updated_ticks) /
                kTicksPerSecond;
  }
  position = std::max(position, 0.0);
  return duration_seconds > 0 ? std::min(position, duration_seconds)
                              : position;
}

#endif  // RUNNER_TRACK_CLOCK_H_
