# @fugood/react-native-audio-pcm-stream

Get live audio stream data for React Native. Ideal for live voice recognition (transcribing), noise monitoring, and real-time audio analysis.

**🚀 New Architecture Support**: This library is being migrated to TurboModules (New Architecture) for better type safety and performance. See [MIGRATION.md](MIGRATION.md) for details.

This module is modified from [react-native-audio-record](https://github.com/goodatlas/react-native-audio-record). Instead of saving to an audio file, it only emits events with live data. By doing this, it can reduce memory usage and eliminate file operation overhead in case that an audio file is not necessary (e.g. live transcribing).

## Install

```bash
yarn add @fugood/react-native-audio-pcm-stream
cd ios
pod install
```

**Version Note**:

- **v1.3.x**: Legacy architecture (Obj-C/Java) with adaptive batching
- **v2.0.0**: New Architecture (TurboModules) with Swift/Kotlin - Fully implemented, ready for testing

See [MIGRATION.md](MIGRATION.md) for upgrade guide and TurboModules details.

## Add Microphone Permissions

### iOS

Add these lines to `ios/[YOUR_APP_NAME]/Info.plist`:

```xml
<key>NSMicrophoneUsageDescription</key>
<string>We need your permission to use the microphone.</string>
```

### Android

Add the following line to `android/app/src/main/AndroidManifest.xml`:

```xml
<uses-permission android:name="android.permission.RECORD_AUDIO" />
```

## Usage

### Basic Usage

```javascript
import LiveAudioStream from "@fugood/react-native-audio-pcm-stream";

const options = {
  sampleRate: 32000, // default is 44100 but 32000 is adequate for accurate voice recognition
  channels: 1, // 1 or 2, default 1
  bitsPerSample: 16, // 8 or 16, default 16
  audioSource: 6, // android only (see below)
  bufferSize: 4096, // default is 2048
  eventBatchInterval: 50, // Adaptive batching: 0=disable, 10-100=adaptive ms (default 50)
};

try {
  await LiveAudioStream.init(options);
  await LiveAudioStream.start();
} catch (error) {
  console.error("Audio stream error:", error);
}

LiveAudioStream.on("data", (data) => {
  // base64-encoded audio data chunks
  // Decoding example:
  // var chunk = Buffer.from(data, 'base64');
});

// Later...
try {
  await LiveAudioStream.stop();
} catch (error) {
  console.error("Stop error:", error);
}
```

### Check Permissions

```javascript
import LiveAudioStream from "@fugood/react-native-audio-pcm-stream";

const hasPermission = await LiveAudioStream.checkPermission();
console.log("Has permission:", hasPermission);
```

### Adaptive Event Batching

The library implements adaptive event batching to reduce React Native bridge overhead:

- **Default**: 50ms batch interval (20 events/second)
- **Range**: 10-100ms adaptive (10-100 events/second)
- **Disable**: Set `eventBatchInterval: 0` for immediate emission (~215 events/second)

The adaptive algorithm monitors JavaScript thread performance and automatically adjusts:

- **Fast JS thread** → Increases batch size (decreases frequency, 10-50ms)
- **Slow JS thread** → Decreases batch size (increases frequency, 50-100ms)

For most use cases (voice recognition, streaming), 10-50ms latency is imperceptible and provides 10-20x performance improvement.

```javascript
// Disable batching for ultra-low latency (<20ms)
const options = {
  sampleRate: 44100,
  eventBatchInterval: 0, // No batching
};

// Use default adaptive batching (recommended)
const options = {
  sampleRate: 44100,
  eventBatchInterval: 50, // 50ms = 20 events/sec
};
```

### Audio Source Configuration

`audioSource` should be one of the constant values from [Android MediaRecorder.AudioSource](https://developer.android.com/reference/android/media/MediaRecorder.AudioSource). Default value is `6` (`VOICE_RECOGNITION`).

- `6` = VOICE_RECOGNITION (default, optimized for voice recognition)
- `1` = MIC (basic microphone)
- `0` = DEFAULT (system default)
- `5` = CAMCORDER (camcorder, often works when others don't)

### Decode Base64 Data

Use third-party modules like [buffer](https://www.npmjs.com/package/buffer) to decode base64 data:

```javascript
// yarn add buffer
import { Buffer } from "buffer";

LiveAudioStream.on("data", (data) => {
  const chunk = Buffer.from(data, "base64");
  // Process PCM audio data
});
```

## API Reference

### `init(options: Options): Promise<void>`

Initialize the audio recorder with the given options.

**Options:**

- `sampleRate?: number` - Audio sample rate in Hz (default: 44100)
- `channels?: 1 | 2` - Number of audio channels (default: 1)
- `bitsPerSample?: 8 | 16` - Bits per sample (default: 16)
- `audioSource?: number` - Android audio source (default: 6)
- `bufferSize?: number` - Buffer size in bytes (default: 2048)
- `eventBatchInterval?: 0 | number` - Batch interval in ms, 0=disable, 10-100=adaptive (default: 50)

### `start(): Promise<void>`

Start recording audio. Must call `init()` first.

### `stop(): Promise<void>`

Stop recording audio and flush any remaining batched data.

### `checkPermission(): Promise<boolean>`

Check if RECORD_AUDIO permission is granted.

### `on(event: 'data', callback: (data: string) => void): { remove: () => void }`

Subscribe to audio data events. Returns a subscription object with a `remove()` method.

## Error Codes

The following error codes may be returned in rejected promises:

- `NOT_INITIALIZED` - Audio recorder not initialized. Call `init()` first.
- `ALREADY_RECORDING` - Already recording. Call `stop()` first.
- `NOT_RECORDING` - Not currently recording.
- `PERMISSION_DENIED` - RECORD_AUDIO permission not granted.
- `START_FAILED` - Failed to start recording.
- `AUDIO_RECORD_INIT_FAILED` - AudioRecord initialization failed.
- `AUDIO_SESSION_FAILED` - AVAudioSession configuration failed (iOS).
- `AUDIO_QUEUE_FAILED` - AudioQueue initialization failed (iOS).
- `BUFFER_ALLOC_FAILED` - Failed to allocate audio buffer (iOS).
- `INIT_FAILED` - General initialization failure.

## Version History

### v1.3.0 (Breaking Changes)

**Breaking Changes:**

- `init()`, `start()`, and `stop()` now return `Promise<void>` instead of `void`
- `hasPermission()` method removed. Use `checkPermission()` instead.

**New Features:**

- Added Promise-based API for better error handling
- Implemented adaptive event batching to reduce bridge overhead
- Added `eventBatchInterval` option
- Fixed memory leaks and thread safety issues
- Improved error messages with specific error codes

**Migration Guide:**

```javascript
// Before (v1.2.x and earlier)
LiveAudioStream.init(options);
LiveAudioStream.start();
// ... use audio data
LiveAudioStream.stop();

// After (v1.3.0+)
try {
  await LiveAudioStream.init(options);
  await LiveAudioStream.start();
  // ... use audio data
  await LiveAudioStream.stop();
} catch (error) {
  console.error("Audio stream error:", error);
}
```

## Credits/References

- [react-native-audio-record](https://github.com/goodatlas/react-native-audio-record)
- [iOS Audio Queues](https://developer.apple.com/library/content/documentation/MusicAudio/Conceptual/AudioQueueProgrammingGuide)
- [Android AudioRecord](https://developer.android.com/reference/android/media/AudioRecord.html)
- [cordova-plugin-audioinput](https://github.com/edimuj/cordova-plugin-audioinput)
- [react-native-recording](https://github.com/qiuxiang/react-native-recording)
- [SpeakHere](https://github.com/shaojiankui/SpeakHere)
- [ringdroid](https://github.com/google/ringdroid)

## License

MIT
