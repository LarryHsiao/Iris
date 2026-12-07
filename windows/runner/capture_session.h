#ifndef RUNNER_CAPTURE_SESSION_H_
#define RUNNER_CAPTURE_SESSION_H_

#include <audioclient.h>
#include <mmdeviceapi.h>
#include <windows.h>
#include <wrl/client.h>

#include <string>
#include <vector>

#include "sample_format.h"

// One WASAPI loopback stream on the default render device, opened on a COM
// MTA thread. It stops the stream when destroyed.
class CaptureSession {
 public:
  CaptureSession() = default;
  ~CaptureSession();

  CaptureSession(const CaptureSession&) = delete;
  CaptureSession& operator=(const CaptureSession&) = delete;

  HRESULT Open();

  // Appends every pending packet, mixed to mono. A failed HRESULT (e.g.
  // AUDCLNT_E_DEVICE_INVALIDATED) means the stream must be reopened.
  HRESULT Drain(std::vector<float>& mono);

  // True when the default render device is no longer the one opened.
  bool DefaultDeviceChanged() const;

  int sample_rate() const { return sample_rate_; }

 private:
  HRESULT OpenDevice();
  HRESULT OpenStream();

  Microsoft::WRL::ComPtr<IMMDeviceEnumerator> enumerator_;
  Microsoft::WRL::ComPtr<IMMDevice> device_;
  Microsoft::WRL::ComPtr<IAudioClient> client_;
  Microsoft::WRL::ComPtr<IAudioCaptureClient> capture_;
  std::wstring device_id_;
  FrameLayout layout_;
  int sample_rate_ = 0;
  bool started_ = false;
};

#endif  // RUNNER_CAPTURE_SESSION_H_
