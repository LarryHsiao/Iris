#ifndef RUNNER_COM_SCOPE_H_
#define RUNNER_COM_SCOPE_H_

#include <objbase.h>

// Initialises COM on the current thread for its lifetime; uninitialises only
// when initialisation succeeded.
class ComScope {
 public:
  explicit ComScope(DWORD apartment)
      : result_(::CoInitializeEx(nullptr, apartment)) {}
  ~ComScope() {
    if (SUCCEEDED(result_)) {
      ::CoUninitialize();
    }
  }

  ComScope(const ComScope&) = delete;
  ComScope& operator=(const ComScope&) = delete;

  HRESULT result() const { return result_; }

 private:
  HRESULT result_;
};

#endif  // RUNNER_COM_SCOPE_H_
