#include "task_thread.h"

#include <windows.h>

#include <utility>

#include "com_scope.h"

TaskThread::TaskThread() : thread_([this] { Run(); }) {}

TaskThread::~TaskThread() {
  {
    std::lock_guard<std::mutex> lock(mutex_);
    stopping_ = true;
  }
  wake_.notify_one();
  if (thread_.joinable()) {
    thread_.join();
  }
}

void TaskThread::Post(std::function<void()> task) {
  {
    std::lock_guard<std::mutex> lock(mutex_);
    tasks_.push_back(std::move(task));
  }
  wake_.notify_one();
}

bool TaskThread::Next(std::function<void()>& task) {
  std::unique_lock<std::mutex> lock(mutex_);
  wake_.wait(lock, [this] { return stopping_ || !tasks_.empty(); });
  if (tasks_.empty()) {
    return false;
  }
  task = std::move(tasks_.front());
  tasks_.pop_front();
  return true;
}

void TaskThread::Run() {
  // Tasks run even if COM refused to initialise; each reports its own
  // failure through the HRESULTs it receives.
  ComScope com(COINIT_MULTITHREADED);
  std::function<void()> task;
  while (Next(task)) {
    task();
    task = nullptr;
  }
}
