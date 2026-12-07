#include "sample_format.h"

#include <ks.h>
#include <ksmedia.h>

#include <cstring>

namespace {

constexpr float kInt16Scale = 1.0f / 32768.0f;
constexpr float kInt24Scale = 1.0f / 8388608.0f;
constexpr float kInt32Scale = 1.0f / 2147483648.0f;

bool IsFloat(const WAVEFORMATEX& format) {
  if (format.wFormatTag == WAVE_FORMAT_IEEE_FLOAT) {
    return true;
  }
  if (format.wFormatTag != WAVE_FORMAT_EXTENSIBLE) {
    return false;
  }
  const auto& extensible = reinterpret_cast<const WAVEFORMATEXTENSIBLE&>(format);
  return IsEqualGUID(extensible.SubFormat, KSDATAFORMAT_SUBTYPE_IEEE_FLOAT);
}

bool IsPcm(const WAVEFORMATEX& format) {
  if (format.wFormatTag == WAVE_FORMAT_PCM) {
    return true;
  }
  if (format.wFormatTag != WAVE_FORMAT_EXTENSIBLE) {
    return false;
  }
  const auto& extensible = reinterpret_cast<const WAVEFORMATEXTENSIBLE&>(format);
  return IsEqualGUID(extensible.SubFormat, KSDATAFORMAT_SUBTYPE_PCM);
}

SampleEncoding PcmEncoding(WORD bits) {
  switch (bits) {
    case 16:
      return SampleEncoding::kInt16;
    case 24:
      return SampleEncoding::kInt24;
    case 32:
      return SampleEncoding::kInt32;
    default:
      return SampleEncoding::kUnsupported;
  }
}

float ReadSample(const BYTE* at, SampleEncoding encoding) {
  switch (encoding) {
    case SampleEncoding::kFloat32: {
      float value;
      std::memcpy(&value, at, sizeof(value));
      return value;
    }
    case SampleEncoding::kInt16: {
      int16_t value;
      std::memcpy(&value, at, sizeof(value));
      return value * kInt16Scale;
    }
    case SampleEncoding::kInt24: {
      // Little-endian, sign carried by shifting the top byte into place.
      const int32_t value = static_cast<int32_t>(
          (static_cast<uint32_t>(at[0]) << 8) |
          (static_cast<uint32_t>(at[1]) << 16) |
          (static_cast<uint32_t>(at[2]) << 24)) >> 8;
      return value * kInt24Scale;
    }
    case SampleEncoding::kInt32: {
      int32_t value;
      std::memcpy(&value, at, sizeof(value));
      return value * kInt32Scale;
    }
    default:
      return 0.0f;
  }
}

}  // namespace

FrameLayout LayoutOf(const WAVEFORMATEX& format) {
  FrameLayout layout;
  layout.channels = format.nChannels;
  layout.block_align = format.nBlockAlign;
  if (IsFloat(format) && format.wBitsPerSample == 32) {
    layout.encoding = SampleEncoding::kFloat32;
  } else if (IsPcm(format)) {
    layout.encoding = PcmEncoding(format.wBitsPerSample);
  }
  if (layout.channels == 0 ||
      layout.block_align < layout.channels * (format.wBitsPerSample / 8)) {
    layout.encoding = SampleEncoding::kUnsupported;
  }
  return layout;
}

void AppendMono(const BYTE* data, uint32_t frames, const FrameLayout& layout,
                std::vector<float>& out) {
  if (layout.encoding == SampleEncoding::kUnsupported) {
    return;
  }
  const size_t sample_bytes = layout.block_align / layout.channels;
  const float share = 1.0f / layout.channels;
  out.reserve(out.size() + frames);
  for (uint32_t frame = 0; frame < frames; ++frame) {
    const BYTE* at = data + static_cast<size_t>(frame) * layout.block_align;
    float sum = 0.0f;
    for (uint16_t channel = 0; channel < layout.channels; ++channel) {
      sum += ReadSample(at + channel * sample_bytes, layout.encoding);
    }
    out.push_back(sum * share);
  }
}
