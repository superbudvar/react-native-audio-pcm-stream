#include "AudioBufferManager.h"
#include <algorithm>

namespace audio {

const char* AudioBufferManager::getBase64Alphabet() {
  static constexpr char alphabet[] =
      "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
  return alphabet;
}

AudioBufferManager& AudioBufferManager::getInstance() {
  static AudioBufferManager instance;
  return instance;
}

void AudioBufferManager::initialize(size_t bufferSize) {
  bufferSize_ = bufferSize;
  batchBuffer_.clear();
  batchBuffer_.reserve(bufferSize_ * 2);
  currentBatchInterval_ = DEFAULT_INTERVAL;
  minBatchInterval_ = DEFAULT_MIN_INTERVAL;
  maxBatchInterval_ = DEFAULT_MAX_INTERVAL;
  lastEmitTime_ = std::chrono::steady_clock::now();
}

void AudioBufferManager::reset() {
  batchBuffer_.clear();
  currentBatchInterval_ = DEFAULT_INTERVAL;
  lastEmitTime_ = std::chrono::steady_clock::now();
}

std::string AudioBufferManager::encodeBase64(
    const unsigned char* data,
    size_t size) {
  const char* alphabet = getBase64Alphabet();
  std::string result;
  result.reserve((size + 2) / 3 * 4);

  uint32_t value = 0;
  int bits = 0;

  for (size_t i = 0; i < size; ++i) {
    value = (value << 8) | data[i];
    bits += 8;

    while (bits >= 6) {
      result.push_back(alphabet[(value >> (bits - 6)) & 0x3F]);
      bits -= 6;
    }
  }

  if (bits > 0) {
    result.push_back(alphabet[(value << (6 - bits)) & 0x3F]);
  }

  while (result.size() % 4 != 0) {
    result.push_back('=');
  }

  return result;
}

std::string AudioBufferManager::processAndBatch(
    const uint8_t* data,
    size_t size) {
  auto now = std::chrono::steady_clock::now();
  auto elapsed = std::chrono::duration_cast<std::chrono::milliseconds>(
      now - lastEmitTime_).count();

  std::string encodedData = encodeBase64(data, size);
  batchBuffer_ += encodedData;

  if (elapsed >= currentBatchInterval_) {
    std::string result;
    result.swap(batchBuffer_);
    lastEmitTime_ = now;
    return result;
  }

  return "";
}

std::string AudioBufferManager::flush() {
  std::string result;
  result.swap(batchBuffer_);
  return result;
}

void AudioBufferManager::setInterval(int intervalMs) {
  if (intervalMs == 0) {
    currentBatchInterval_ = 0;
  } else {
    currentBatchInterval_ = std::clamp(
        intervalMs,
        minBatchInterval_,
        maxBatchInterval_);
  }
}

void AudioBufferManager::adjustIntervalBasedOnPerformance(long emitDurationUs) {
  double emitDurationMs = emitDurationUs / 1000.0;

  if (emitDurationMs < currentBatchInterval_ / 3.0) {
    currentBatchInterval_ = std::min(
        currentBatchInterval_ * 2,
        maxBatchInterval_);
  } else if (emitDurationMs > currentBatchInterval_ * 2.0) {
    currentBatchInterval_ = std::max(
        currentBatchInterval_ / 2,
        minBatchInterval_);
  }
}

} // namespace audio
