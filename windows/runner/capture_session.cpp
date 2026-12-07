#include "capture_session.h"

#include <memory>

namespace {

// 200 ms of device buffer, in 100 ns units.
constexpr REFERENCE_TIME kBufferDuration = 2'000'000;

struct CoTaskMemDeleter {
  void operator()(void* memory) const { ::CoTaskMemFree(memory); }
};

template <typename T>
using CoTaskMemPtr = std::unique_ptr<T, CoTaskMemDeleter>;

HRESULT DeviceIdOf(IMMDevice* device, std::wstring& id) {
  LPWSTR raw = nullptr;
  const HRESULT hr = device->GetId(&raw);
  CoTaskMemPtr<wchar_t> owned(raw);
  if (SUCCEEDED(hr) && owned) {
    id = owned.get();
  }
  return hr;
}

}  // namespace

CaptureSession::~CaptureSession() {
  if (started_ && client_) {
    client_->Stop();
  }
}

HRESULT CaptureSession::Open() {
  HRESULT hr = OpenDevice();
  if (SUCCEEDED(hr)) {
    hr = OpenStream();
  }
  return hr;
}

HRESULT CaptureSession::OpenDevice() {
  HRESULT hr = ::CoCreateInstance(__uuidof(MMDeviceEnumerator), nullptr,
                                  CLSCTX_ALL, IID_PPV_ARGS(&enumerator_));
  if (FAILED(hr)) {
    return hr;
  }
  hr = enumerator_->GetDefaultAudioEndpoint(eRender, eConsole, &device_);
  if (FAILED(hr)) {
    return hr;
  }
  hr = DeviceIdOf(device_.Get(), device_id_);
  if (FAILED(hr)) {
    return hr;
  }
  return device_->Activate(__uuidof(IAudioClient), CLSCTX_ALL, nullptr,
                           reinterpret_cast<void**>(client_.GetAddressOf()));
}

HRESULT CaptureSession::OpenStream() {
  WAVEFORMATEX* raw_format = nullptr;
  HRESULT hr = client_->GetMixFormat(&raw_format);
  CoTaskMemPtr<WAVEFORMATEX> format(raw_format);
  if (FAILED(hr)) {
    return hr;
  }
  layout_ = LayoutOf(*format);
  if (layout_.encoding == SampleEncoding::kUnsupported) {
    return AUDCLNT_E_UNSUPPORTED_FORMAT;
  }
  sample_rate_ = static_cast<int>(format->nSamplesPerSec);
  hr = client_->Initialize(AUDCLNT_SHAREMODE_SHARED, AUDCLNT_STREAMFLAGS_LOOPBACK,
                           kBufferDuration, 0, format.get(), nullptr);
  if (FAILED(hr)) {
    return hr;
  }
  hr = client_->GetService(IID_PPV_ARGS(&capture_));
  if (FAILED(hr)) {
    return hr;
  }
  hr = client_->Start();
  started_ = SUCCEEDED(hr);
  return hr;
}

HRESULT CaptureSession::Drain(std::vector<float>& mono) {
  UINT32 packet = 0;
  HRESULT hr = capture_->GetNextPacketSize(&packet);
  while (SUCCEEDED(hr) && packet > 0) {
    BYTE* data = nullptr;
    UINT32 frames = 0;
    DWORD flags = 0;
    hr = capture_->GetBuffer(&data, &frames, &flags, nullptr, nullptr);
    if (FAILED(hr)) {
      return hr;
    }
    if (flags & AUDCLNT_BUFFERFLAGS_SILENT) {
      mono.insert(mono.end(), frames, 0.0f);
    } else {
      AppendMono(data, frames, layout_, mono);
    }
    hr = capture_->ReleaseBuffer(frames);
    if (SUCCEEDED(hr)) {
      hr = capture_->GetNextPacketSize(&packet);
    }
  }
  return hr;
}

bool CaptureSession::DefaultDeviceChanged() const {
  Microsoft::WRL::ComPtr<IMMDevice> current;
  if (FAILED(enumerator_->GetDefaultAudioEndpoint(eRender, eConsole,
                                                  &current))) {
    // No default device at all: the one we hold is gone too.
    return true;
  }
  std::wstring id;
  if (FAILED(DeviceIdOf(current.Get(), id))) {
    return true;
  }
  return id != device_id_;
}
