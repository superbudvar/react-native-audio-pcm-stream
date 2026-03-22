#pragma once

#include <string>
#include <vector>
#include <chrono>
#include <cstring>

namespace audio {

class AudioBufferManager {
 public:
  static AudioBufferManager& getInstance();

  void initialize(size_t bufferSize);
  void reset();

  std::string processAndBatch(
      const uint8_t* data,
      size_t size);

  std::string flush();

  void setInterval(int intervalMs);
  void adjustIntervalBasedOnPerformance(long emitDurationUs);

  size_t getCurrentBatchSize() const { return batchBuffer_.size(); }

 private:
  AudioBufferManager() = default;
  ~AudioBufferManager() = default;
  AudioBufferManager(const AudioBufferManager&) = delete;
  AudioBufferManager& operator=(const AudioBufferManager&) = delete;

  std::string batchBuffer_;
  size_t bufferSize_;
  int currentBatchInterval_;
  int minBatchInterval_;
  int maxBatchInterval_;
  std::chrono::steady_clock::time_point lastEmitTime_;

  static constexpr int DEFAULT_MIN_INTERVAL = 10;
  static constexpr int DEFAULT_MAX_INTERVAL = 100;
  static constexpr int DEFAULT_INTERVAL = 20;

  static std::string encodeBase64(
      const unsigned char* data,
      size_t size);

  static const char* getBase64Alphabet();
};

} // namespace audio
