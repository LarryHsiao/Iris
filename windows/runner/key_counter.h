#ifndef RUNNER_KEY_COUNTER_H_
#define RUNNER_KEY_COUNTER_H_

#include <windows.h>

#include <cstdint>
#include <future>
#include <thread>

// Counts key presses system-wide through a low-level keyboard hook on its own
// message-loop thread. Only a count is kept: no key identity is stored,
// logged or sent. Holding a key down counts once (auto-repeat is skipped).
class KeyCounter {
 public:
  KeyCounter() = default;
  ~KeyCounter();

  KeyCounter(const KeyCounter&) = delete;
  KeyCounter& operator=(const KeyCounter&) = delete;

  // Installs the hook and resets the count; true when the hook is live.
  bool Start();
  void Stop();

  int64_t count() const;

 private:
  static LRESULT CALLBACK HookProc(int code, WPARAM wparam,
                                   LPARAM lparam) noexcept;
  static void Record(WPARAM message, DWORD virtual_key);
  void Run(std::promise<bool> started);

  std::thread thread_;
  DWORD thread_id_ = 0;
};

#endif  // RUNNER_KEY_COUNTER_H_
