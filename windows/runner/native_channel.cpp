#include "native_channel.h"

#include <flutter/standard_method_codec.h>

#include <string>
#include <utility>

using flutter::EncodableMap;
using flutter::EncodableValue;

namespace {

constexpr char kChannelName[] = "iris/native";

EncodableValue EncodeTrack(const TrackInfo& track) {
  EncodableMap map{
      {EncodableValue("id"), EncodableValue(track.id)},
      {EncodableValue("title"), EncodableValue(track.title)},
      {EncodableValue("artist"), EncodableValue(track.artist)},
      {EncodableValue("position"), EncodableValue(track.position_seconds)},
      {EncodableValue("duration"), EncodableValue(track.duration_seconds)},
      {EncodableValue("isPlaying"), EncodableValue(track.playing)},
  };
  map[EncodableValue("artwork")] = track.artwork.empty()
                                       ? EncodableValue()
                                       : EncodableValue(track.artwork);
  return EncodableValue(std::move(map));
}

EncodableValue EncodeAudio(const AudioSnapshot& snapshot) {
  return EncodableValue(EncodableMap{
      {EncodableValue("sampleRate"), EncodableValue(snapshot.sample_rate)},
      {EncodableValue("samples"), EncodableValue(snapshot.samples)},
  });
}

}  // namespace

NativeChannel::NativeChannel(flutter::BinaryMessenger* messenger)
    : channel_(std::make_unique<flutter::MethodChannel<EncodableValue>>(
          messenger, kChannelName,
          &flutter::StandardMethodCodec::GetInstance())) {
  channel_->SetMethodCallHandler(
      [this](const Call& call, std::unique_ptr<Result> result) {
        Handle(call, std::move(result));
      });
}

NativeChannel::~NativeChannel() { channel_->SetMethodCallHandler(nullptr); }

void NativeChannel::Handle(const Call& call, std::unique_ptr<Result> result) {
  const std::string& method = call.method_name();
  SharedResult shared(std::move(result));
  if (method == "track") {
    Track(shared);
  } else if (method == "playPause") {
    PlayPause(shared);
  } else if (method == "startAudio") {
    StartAudio(shared);
  } else if (method == "stopAudio") {
    audio_.Stop();
    shared->Success();
  } else if (method == "readAudio") {
    ReadAudio(shared);
  } else if (method == "startKeyCounter") {
    StartKeyCounter(shared);
  } else if (method == "stopKeyCounter") {
    keys_.Stop();
    shared->Success();
  } else if (method == "keyCount") {
    shared->Success(EncodableValue(keys_.count()));
  } else {
    shared->NotImplemented();
  }
}

void NativeChannel::Track(SharedResult result) {
  spotify_.Track([queue = &main_queue_, result](std::optional<TrackInfo> track) {
    queue->Post([result, track = std::move(track)] {
      result->Success(track ? EncodeTrack(*track) : EncodableValue());
    });
  });
}

void NativeChannel::PlayPause(SharedResult result) {
  spotify_.PlayPause([queue = &main_queue_, result] {
    queue->Post([result] { result->Success(); });
  });
}

void NativeChannel::StartAudio(SharedResult result) {
  audio_.Start([queue = &main_queue_, result](bool opened) {
    queue->Post([result, opened] { result->Success(EncodableValue(opened)); });
  });
}

void NativeChannel::ReadAudio(SharedResult result) {
  const auto snapshot = audio_.Latest();
  result->Success(snapshot ? EncodeAudio(*snapshot) : EncodableValue());
}

void NativeChannel::StartKeyCounter(SharedResult result) {
  result->Success(EncodableValue(keys_.Start()));
}
