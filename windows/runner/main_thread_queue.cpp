#include "main_thread_queue.h"

#include <utility>

namespace {

constexpr wchar_t kWindowClass[] = L"IRIS_MAIN_THREAD_QUEUE";
constexpr UINT kWakeMessage = WM_APP + 1;

void RegisterQueueClass() {
  WNDCLASSW window_class{};
  window_class.lpfnWndProc = ::DefWindowProcW;
  window_class.hInstance = ::GetModuleHandleW(nullptr);
  window_class.lpszClassName = kWindowClass;
  // A second registration fails with ERROR_CLASS_ALREADY_EXISTS, which is
  // harmless: the class is process-wide.
  ::RegisterClassW(&window_class);
}

}  // namespace

MainThreadQueue::MainThreadQueue() {
  RegisterQueueClass();
  window_ = ::CreateWindowExW(0, kWindowClass, L"", 0, 0, 0, 0, 0,
                              HWND_MESSAGE, nullptr,
                              ::GetModuleHandleW(nullptr), nullptr);
  if (window_) {
    ::SetWindowLongPtrW(window_, GWLP_USERDATA,
                        reinterpret_cast<LONG_PTR>(this));
    ::SetWindowLongPtrW(window_, GWLP_WNDPROC,
                        reinterpret_cast<LONG_PTR>(&MainThreadQueue::WndProc));
  }
}

MainThreadQueue::~MainThreadQueue() {
  if (window_) {
    ::SetWindowLongPtrW(window_, GWLP_USERDATA, 0);
    ::DestroyWindow(window_);
  }
}

void MainThreadQueue::Post(std::function<void()> task) {
  {
    std::lock_guard<std::mutex> lock(mutex_);
    tasks_.push_back(std::move(task));
  }
  if (window_) {
    ::PostMessageW(window_, kWakeMessage, 0, 0);
  }
}

void MainThreadQueue::RunPending() {
  std::deque<std::function<void()>> ready;
  {
    std::lock_guard<std::mutex> lock(mutex_);
    ready.swap(tasks_);
  }
  for (auto& task : ready) {
    task();
  }
}

// static
LRESULT CALLBACK MainThreadQueue::WndProc(HWND window, UINT message,
                                          WPARAM wparam,
                                          LPARAM lparam) noexcept {
  if (message == kWakeMessage) {
    auto* queue = reinterpret_cast<MainThreadQueue*>(
        ::GetWindowLongPtrW(window, GWLP_USERDATA));
    if (queue) {
      queue->RunPending();
    }
    return 0;
  }
  return ::DefWindowProcW(window, message, wparam, lparam);
}
