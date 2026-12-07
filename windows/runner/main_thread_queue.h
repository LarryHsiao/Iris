#ifndef RUNNER_MAIN_THREAD_QUEUE_H_
#define RUNNER_MAIN_THREAD_QUEUE_H_

#include <windows.h>

#include <deque>
#include <functional>
#include <mutex>

// Runs tasks on the thread that created it (the platform thread), via a
// message-only window. Any thread may Post; tasks still queued when the
// queue is destroyed are dropped unrun.
class MainThreadQueue {
 public:
  MainThreadQueue();
  ~MainThreadQueue();

  MainThreadQueue(const MainThreadQueue&) = delete;
  MainThreadQueue& operator=(const MainThreadQueue&) = delete;

  void Post(std::function<void()> task);

 private:
  static LRESULT CALLBACK WndProc(HWND window, UINT message, WPARAM wparam,
                                  LPARAM lparam) noexcept;
  void RunPending();

  HWND window_ = nullptr;
  std::mutex mutex_;
  std::deque<std::function<void()>> tasks_;
};

#endif  // RUNNER_MAIN_THREAD_QUEUE_H_
