#ifndef RUNNER_SPOTIFY_SESSION_H_
#define RUNNER_SPOTIFY_SESSION_H_

#include <cstdint>
#include <functional>
#include <memory>
#include <optional>
#include <string>
#include <vector>

#include "task_thread.h"

struct TrackInfo {
  std::string id;
  std::string title;
  std::string artist;
  double position_seconds = 0;
  double duration_seconds = 0;
  bool playing = false;
  std::vector<uint8_t> artwork;
};

// Spotify's entry in the Windows global media transport controls. Every
// WinRT call runs on a private MTA thread; callbacks fire on that thread.
class SpotifySession {
 public:
  using TrackCallback = std::function<void(std::optional<TrackInfo>)>;
  using DoneCallback = std::function<void()>;

  SpotifySession();
  ~SpotifySession();

  SpotifySession(const SpotifySession&) = delete;
  SpotifySession& operator=(const SpotifySession&) = delete;

  void Track(TrackCallback done);
  void PlayPause(DoneCallback done);

 private:
  struct State;  // WinRT objects, touched only on the worker thread.

  std::unique_ptr<State> state_;
  TaskThread worker_;
};

#endif  // RUNNER_SPOTIFY_SESSION_H_
