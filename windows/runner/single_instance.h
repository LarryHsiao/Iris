#ifndef RUNNER_SINGLE_INSTANCE_H_
#define RUNNER_SINGLE_INSTANCE_H_

#include <windows.h>

// Holds a session-wide named mutex for the process lifetime. The first
// process to create it is primary; later launches see it already exists.
class SingleInstance {
 public:
  SingleInstance();
  ~SingleInstance();

  SingleInstance(const SingleInstance&) = delete;
  SingleInstance& operator=(const SingleInstance&) = delete;

  bool primary() const { return primary_; }

 private:
  HANDLE mutex_ = nullptr;
  bool primary_ = false;
};

#endif  // RUNNER_SINGLE_INSTANCE_H_
