#include "spotify_session.h"

#include <winrt/Windows.Foundation.Collections.h>
#include <winrt/Windows.Foundation.h>
#include <winrt/Windows.Media.Control.h>
#include <winrt/Windows.Storage.Streams.h>

#include <chrono>
#include <utility>

#include "track_clock.h"

namespace media = winrt::Windows::Media::Control;
namespace streams = winrt::Windows::Storage::Streams;

using Manager = media::GlobalSystemMediaTransportControlsSessionManager;
using Session = media::GlobalSystemMediaTransportControlsSession;
using PlaybackStatus =
    media::GlobalSystemMediaTransportControlsSessionPlaybackStatus;

namespace {

constexpr wchar_t kSpotifyMarker[] = L"Spotify";
constexpr uint32_t kMaxArtworkBytes = 8 * 1024 * 1024;
constexpr int kArtworkAttempts = 3;

double Seconds(winrt::Windows::Foundation::TimeSpan span) {
  return std::chrono::duration<double>(span).count();
}

bool IsSpotify(const Session& session) {
  return std::wstring_view(session.SourceAppUserModelId())
             .find(kSpotifyMarker) != std::wstring_view::npos;
}

std::vector<uint8_t> ReadThumbnail(
    const streams::IRandomAccessStreamReference& reference) {
  if (!reference) {
    return {};
  }
  auto stream = reference.OpenReadAsync().get();
  const uint64_t size = stream.Size();
  if (size == 0 || size > kMaxArtworkBytes) {
    return {};
  }
  streams::DataReader reader(stream);
  const uint32_t loaded = reader.LoadAsync(static_cast<uint32_t>(size)).get();
  std::vector<uint8_t> bytes(loaded);
  reader.ReadBytes(bytes);
  return bytes;
}

}  // namespace

struct SpotifySession::State {
  Manager manager{nullptr};
  std::string artwork_id;
  std::vector<uint8_t> artwork;
  int artwork_attempts = 0;

  std::optional<Session> FindSession();
  std::optional<TrackInfo> ReadTrack();
  std::vector<uint8_t> ArtworkFor(
      const std::string& id,
      const streams::IRandomAccessStreamReference& thumbnail);
  void Release();
};

std::optional<Session> SpotifySession::State::FindSession() {
  if (!manager) {
    manager = Manager::RequestAsync().get();
  }
  const auto current = manager.GetCurrentSession();
  if (current && IsSpotify(current)) {
    return current;
  }
  for (const auto& session : manager.GetSessions()) {
    if (IsSpotify(session)) {
      return session;
    }
  }
  return std::nullopt;
}

std::vector<uint8_t> SpotifySession::State::ArtworkFor(
    const std::string& id,
    const streams::IRandomAccessStreamReference& thumbnail) {
  if (id != artwork_id) {
    artwork_id = id;
    artwork.clear();
    artwork_attempts = 0;
  }
  // Spotify often publishes the title a moment before the cover, so an empty
  // read is retried a few times before the track is left without one.
  if (artwork.empty() && artwork_attempts < kArtworkAttempts) {
    ++artwork_attempts;
    artwork = ReadThumbnail(thumbnail);
  }
  return artwork;
}

std::optional<TrackInfo> SpotifySession::State::ReadTrack() {
  const auto session = FindSession();
  if (!session) {
    return std::nullopt;
  }
  const auto properties = session->TryGetMediaPropertiesAsync().get();
  TrackInfo track;
  track.title = winrt::to_string(properties.Title());
  track.artist = winrt::to_string(properties.Artist());
  if (track.title.empty()) {
    return std::nullopt;
  }
  track.id = track.artist + track.title;

  const auto playback = session->GetPlaybackInfo();
  track.playing = playback.PlaybackStatus() == PlaybackStatus::Playing;

  const auto timeline = session->GetTimelineProperties();
  track.duration_seconds = Seconds(timeline.EndTime() - timeline.StartTime());
  const auto now = winrt::clock::now();
  track.position_seconds = ExtrapolatedPosition(
      Seconds(timeline.Position() - timeline.StartTime()),
      track.duration_seconds, track.playing,
      timeline.LastUpdatedTime().time_since_epoch().count(),
      now.time_since_epoch().count());

  track.artwork = ArtworkFor(track.id, properties.Thumbnail());
  return track;
}

void SpotifySession::State::Release() {
  manager = nullptr;
  artwork.clear();
}

SpotifySession::SpotifySession() : state_(std::make_unique<State>()) {}

SpotifySession::~SpotifySession() {
  // WinRT references are dropped on the apartment that made them; the worker
  // drains this before it joins.
  worker_.Post([state = state_.get()] { state->Release(); });
}

void SpotifySession::Track(TrackCallback done) {
  worker_.Post([state = state_.get(), done = std::move(done)] {
    std::optional<TrackInfo> track;
    try {
      track = state->ReadTrack();
    } catch (const winrt::hresult_error&) {
      // A stale manager (e.g. the media service restarted) is re-requested
      // on the next call.
      state->manager = nullptr;
    }
    done(std::move(track));
  });
}

void SpotifySession::PlayPause(DoneCallback done) {
  worker_.Post([state = state_.get(), done = std::move(done)] {
    try {
      const auto session = state->FindSession();
      if (session) {
        session->TryTogglePlayPauseAsync().get();
      }
    } catch (const winrt::hresult_error&) {
      state->manager = nullptr;
    }
    done();
  });
}
