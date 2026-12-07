#ifndef RUNNER_NATIVE_CHANNEL_H_
#define RUNNER_NATIVE_CHANNEL_H_

#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>

#include <memory>

#include "key_counter.h"
#include "loopback_capture.h"
#include "main_thread_queue.h"
#include "spotify_session.h"

// The "iris/native" method channel: Spotify now-playing, loopback audio and
// the key-press counter. Construct and destroy on the platform thread.
class NativeChannel {
 public:
  explicit NativeChannel(flutter::BinaryMessenger* messenger);
  ~NativeChannel();

  NativeChannel(const NativeChannel&) = delete;
  NativeChannel& operator=(const NativeChannel&) = delete;

 private:
  using Call = flutter::MethodCall<flutter::EncodableValue>;
  using Result = flutter::MethodResult<flutter::EncodableValue>;
  // Shared so it can ride inside a copyable std::function across threads.
  using SharedResult = std::shared_ptr<Result>;

  void Handle(const Call& call, std::unique_ptr<Result> result);
  void Track(SharedResult result);
  void PlayPause(SharedResult result);
  void StartAudio(SharedResult result);
  void ReadAudio(SharedResult result);
  void StartKeyCounter(SharedResult result);

  // Declaration order is teardown order reversed: the channel stops first,
  // then the workers join, and the queue they post to goes last.
  MainThreadQueue main_queue_;
  SpotifySession spotify_;
  LoopbackCapture audio_;
  KeyCounter keys_;
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;
};

#endif  // RUNNER_NATIVE_CHANNEL_H_
