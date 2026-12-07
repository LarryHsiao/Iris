#ifndef RUNNER_TASK_THREAD_H_
#define RUNNER_TASK_THREAD_H_

#include <condition_variable>
#include <deque>
#include <functional>
#include <mutex>
#include <thread>

// One background thread in the COM multithreaded apartment, running posted
// tasks in order. Destruction runs every task already posted, then joins.
class TaskThread {
 public:
  TaskThread();
  ~TaskThread();

  TaskThread(const TaskThread&) = delete;
  TaskThread& operator=(const TaskThread&) = delete;

  void Post(std::function<void()> task);

 private:
  void Run();
  bool Next(std::function<void()>& task);

  std::mutex mutex_;
  std::condition_variable wake_;
  std::deque<std::function<void()>> tasks_;
  bool stopping_ = false;
  std::thread thread_;
};

#endif  // RUNNER_TASK_THREAD_H_
