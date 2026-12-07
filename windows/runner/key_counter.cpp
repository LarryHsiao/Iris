#include "key_counter.h"

#include <atomic>
#include <bitset>
#include <utility>

namespace {

constexpr size_t kVirtualKeys = 256;

// Shared with the hook procedure, which has no instance pointer. Only one
// counter runs at a time, and |g_held| is touched only on the hook thread.
std::atomic<int64_t> g_count{0};
std::bitset<kVirtualKeys> g_held;

// Unhooks on scope exit, on the thread that hooked.
class HookHandle {
 public:
  explicit HookHandle(HHOOK hook) : hook_(hook) {}
  ~HookHandle() {
    if (hook_) {
      ::UnhookWindowsHookEx(hook_);
    }
  }
  HookHandle(const HookHandle&) = delete;
  HookHandle& operator=(const HookHandle&) = delete;

  explicit operator bool() const { return hook_ != nullptr; }

 private:
  HHOOK hook_;
};

}  // namespace

KeyCounter::~KeyCounter() { Stop(); }

bool KeyCounter::Start() {
  if (thread_.joinable()) {
    return true;
  }
  std::promise<bool> started;
  auto hooked = started.get_future();
  thread_ = std::thread([this, started = std::move(started)]() mutable {
    Run(std::move(started));
  });
  // Installing a hook takes microseconds; the thread has already exited
  // when this reads false.
  const bool ok = hooked.get();
  if (!ok) {
    thread_.join();
  }
  return ok;
}

void KeyCounter::Stop() {
  if (!thread_.joinable()) {
    return;
  }
  ::PostThreadMessageW(thread_id_, WM_QUIT, 0, 0);
  thread_.join();
  thread_id_ = 0;
}

int64_t KeyCounter::count() const { return g_count.load(); }

void KeyCounter::Run(std::promise<bool> started) {
  MSG message;
  // Create this thread's message queue before Stop can post WM_QUIT to it.
  ::PeekMessageW(&message, nullptr, WM_USER, WM_USER, PM_NOREMOVE);
  thread_id_ = ::GetCurrentThreadId();
  g_count = 0;
  g_held.reset();

  HookHandle hook(::SetWindowsHookExW(WH_KEYBOARD_LL, &KeyCounter::HookProc,
                                      ::GetModuleHandleW(nullptr), 0));
  started.set_value(static_cast<bool>(hook));
  if (!hook) {
    return;
  }
  while (::GetMessageW(&message, nullptr, 0, 0) > 0) {
    ::TranslateMessage(&message);
    ::DispatchMessageW(&message);
  }
}

// static
void KeyCounter::Record(WPARAM message, DWORD virtual_key) {
  const size_t key = virtual_key % kVirtualKeys;
  switch (message) {
    case WM_KEYDOWN:
    case WM_SYSKEYDOWN:
      if (!g_held.test(key)) {
        g_held.set(key);
        ++g_count;
      }
      break;
    case WM_KEYUP:
    case WM_SYSKEYUP:
      g_held.reset(key);
      break;
    default:
      break;
  }
}

// static
LRESULT CALLBACK KeyCounter::HookProc(int code, WPARAM wparam,
                                      LPARAM lparam) noexcept {
  if (code == HC_ACTION) {
    const auto* event = reinterpret_cast<const KBDLLHOOKSTRUCT*>(lparam);
    Record(wparam, event->vkCode);
  }
  return ::CallNextHookEx(nullptr, code, wparam, lparam);
}
