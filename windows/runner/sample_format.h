#ifndef RUNNER_SAMPLE_FORMAT_H_
#define RUNNER_SAMPLE_FORMAT_H_

#include <windows.h>
#include <mmreg.h>

#include <cstdint>
#include <vector>

enum class SampleEncoding { kFloat32, kInt16, kInt24, kInt32, kUnsupported };

// How one interleaved frame of the device mix format is laid out.
struct FrameLayout {
  SampleEncoding encoding = SampleEncoding::kUnsupported;
  uint16_t channels = 0;
  uint16_t block_align = 0;
};

FrameLayout LayoutOf(const WAVEFORMATEX& format);

// Appends |frames| frames of |data|, averaged across channels, as floats in
// [-1, 1]. A 24-bit sample in a 32-bit container is left-justified, so it is
// read as kInt32.
void AppendMono(const BYTE* data, uint32_t frames, const FrameLayout& layout,
                std::vector<float>& out);

#endif  // RUNNER_SAMPLE_FORMAT_H_
