#include "single_instance.h"

namespace {

constexpr wchar_t kMutexName[] = L"Local\\Iris.SingleInstance";

}  // namespace

SingleInstance::SingleInstance() {
  mutex_ = ::CreateMutexW(nullptr, FALSE, kMutexName);
  // Without a mutex we cannot tell; letting this launch run beats refusing
  // to start at all.
  primary_ = mutex_ == nullptr || ::GetLastError() != ERROR_ALREADY_EXISTS;
}

SingleInstance::~SingleInstance() {
  if (mutex_) {
    ::CloseHandle(mutex_);
  }
}
