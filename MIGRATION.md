# Migration Guide: Legacy to TurboModules (v1.3.0 → v2.0.0)

## Overview

This migration guide helps you migrate from the legacy React Native architecture to the New Architecture (TurboModules). The library has been refactored with:

- **Type safety** via generated TypeScript specs
- **Performance** via synchronous JSI access
- **Promise-based API** for async operations

**✅ TurboModules Implementation Complete (v2.0.0)**

Both iOS (Swift) and Android (Kotlin) TurboModules are fully implemented and ready for use. The library maintains backward compatibility with the legacy architecture.

## Breaking Changes

### API Changes

**Before (v1.3.0):**

```javascript
import LiveAudioStream from "react-native-live-audio-stream";

LiveAudioStream.init(options);
LiveAudioStream.start();
LiveAudioStream.on("data", (data) => {
  /* ... */
});
LiveAudioStream.stop();
```

**After (v2.0.0):**

```javascript
import LiveAudioStream from "@fugood/react-native-audio-pcm-stream";

try {
  await LiveAudioStream.init(options);
  await LiveAudioStream.start();
  LiveAudioStream.on("data", (data) => {
    /* ... */
  });
  await LiveAudioStream.stop();
} catch (error) {
  console.error("Audio stream error:", error);
}
```

**Key Changes:**

1. `init()`, `start()`, and `stop()` now return `Promise<void>`
2. `hasPermission()` method removed - use `checkPermission()` instead
3. Better error handling with specific error codes

### Error Codes

New error codes returned in rejected Promises:

| Code                       | Description                                          | Platform |
| -------------------------- | ---------------------------------------------------- | -------- |
| `NOT_INITIALIZED`          | Audio recorder not initialized. Call `init()` first. | Both     |
| `ALREADY_RECORDING`        | Already recording. Call `stop()` first.              | Both     |
| `NOT_RECORDING`            | Not currently recording.                             | Both     |
| `PERMISSION_DENIED`        | RECORD_AUDIO permission not granted.                 | Android  |
| `START_FAILED`             | Failed to start recording.                           | Android  |
| `AUDIO_RECORD_INIT_FAILED` | AudioRecord initialization failed.                   | Android  |
| `AUDIO_SESSION_FAILED`     | AVAudioSession configuration failed.                 | iOS      |
| `AUDIO_QUEUE_FAILED`       | AudioQueue initialization failed.                    | iOS      |
| `BUFFER_ALLOC_FAILED`      | Failed to allocate audio buffer.                     | iOS      |
| `INIT_FAILED`              | General initialization failure.                      | Both     |
| `AudioSource exception`    | Audio source not available.                          | Both     |

## Migration Steps

### 1. Update Dependencies

Add to your app's `package.json`:

```json
{
  "dependencies": {
    "react-native": ">=0.72.0"
  }
}
```

**Note:** The minimum version for New Architecture support is React Native 0.72.0.

### 2. Update React Native Configuration

**iOS:**
Ensure your `Podfile` includes the New Architecture flag:

```ruby
# Add this line to your Podfile if not present
use_react_native_modules! # Use New Architecture
```

**Android:**
Update `android/app/build.gradle`:

```gradle
def enableTurboModules(project) {
    // This should already be present in newer RN versions
}
```

### 3. Enable New Architecture

**iOS:**
The module will automatically use TurboModules if New Architecture is enabled in your app. No changes needed to the library code.

**Android:**
The module will automatically use TurboModules if New Architecture is enabled in your app. No changes needed to the library code.

### 4. Test Both Architectures

Since the library maintains backward compatibility, you can test:

1. **Run with Old Architecture** (current default)
2. **Enable New Architecture** in your app
3. Run your tests to ensure everything works

To enable New Architecture in your app:

```javascript
// In `android/app/src/main/java/com/yourapp/MainApplication.java`
import com.facebook.react.bridge.JSPackageFactory;
import com.facebook.react.bridge.ReactPackage;
import com.imxiqi.rnliveaudiostream.RNLiveAudioStreamPackage;
// ... other imports

public class MainApplication extends Application implements ReactApplication {
    @Override
    protected List<ReactPackage> getPackages() {
        return Arrays.<ReactPackage>asList(
            new RNLiveAudioStreamPackage()
        );
    }
}
```

Then in `android/app/proguard-rules.pro`:

```proguard
-keep class com.imxiqi.rnliveaudiostream.**TurboModule**
-keep class com.facebook.react.bridge.turbomodule.NativeArray
```

### 5. Troubleshooting

#### Issue: Module not found

**Error:** `NativeModules.RNLiveAudioStream is null`

**Solution:** Verify New Architecture is enabled in your app

```javascript
// In metro.config.js or app.json
module.exports = {
  __turboModule: true,
};
```

#### Issue: TypeScript compilation errors

**Error:** Generated spec files have compilation errors

**Solution:** Ensure your TypeScript config includes the generated specs:

```json
// tsconfig.json
{
  "compilerOptions": {
    "paths": {
      "android/src/main/java/com/imxiqi/rnliveaudiostream": [
        "android/src/main/java/com/imxiqi/rnliveaudiostream/*"
      ]
    },
    "include": [
      "android/src/main/java/com/imxiqi/rnliveaudiostream/RNLiveAudioStreamSpec"
    ]
  }
}
```

## New Features in v2.0.0

- **✅ TurboModules Support**: Full Swift (iOS) and Kotlin (Android) implementations
- **Type Safety**: Full TypeScript type definitions via Codegen specs
- **Better Performance**: Synchronous JSI access reduces bridge overhead
- **Better Error Handling**: Specific error codes for better debugging
- **Adaptive Batching**: Configurable event batching for optimal performance
- **Generated Specs**: Platform-specific specs auto-generated from TypeScript definitions
- **Backward Compatible**: Legacy architecture still fully supported

## TurboModules Implementation

### File Structure

```
├── NativeLiveAudioStream.ts                          # TypeScript spec (root)
├── ios/
│   ├── RNLiveAudioStream.swift                      # Swift TurboModule
│   ├── RNLiveAudioStream-BridgingHeader.h          # Swift-Obj-C bridge
│   ├── RNLiveAudioStream.m                          # Legacy Obj-C (backward compatible)
│   └── generated/
│       └── RNLiveAudioStreamSpec/
│           ├── RNLiveAudioStreamSpec.h               # Generated iOS spec
│           └── RNLiveAudioStreamSpec-generated.mm    # Generated iOS impl
└── android/
    └── src/main/java/com/imxiqi/rnliveaudiostream/
        ├── RNLiveAudioStreamModule.kt               # Kotlin TurboModule
        ├── RNLiveAudioStreamPackage.kt               # Kotlin module factory
        ├── RNLiveAudioStreamModule.java              # Legacy Java (backward compatible)
        └── NativeLiveAudioStreamSpec.java           # Generated Android spec
```

### Key Improvements

**iOS (Swift):**

- Type-safe API with generated protocols
- Memory-safe with ARC and weak references
- Background thread for Base64 encoding
- Proper Swift error handling

**Android (Kotlin):**

- Type-safe API with generated interfaces
- Null safety throughout
- Coroutines for async operations
- Cleaner, more idiomatic Kotlin code

### Code Generation

Specs are generated automatically via:

```bash
npx react-native codegen --source library --platform all
```

Generated files should not be edited manually as they will be regenerated.

## Compatibility

**Backward Compatible:** The library works in both old and new architectures

- No changes required to your existing code
- Legacy Obj-C/Java implementations remain
- React Native automatically selects the appropriate architecture
- Gradual migration path available

**Gradual Migration:** You can update to TurboModules at your own pace

- Both architectures can coexist during transition period
- Test New Architecture in development first
- Roll back to Old Architecture if issues arise

## Rollback Plan

If you encounter issues with TurboModules, you can disable it:

```javascript
// In your app
const MainApplication = () => {
  return (
    <View>
      <Text>Old Architecture</Text>
      <RNLiveAudioStream />
    </View>
  );
};
```

Then remove the New Architecture flag:

```javascript
module.exports = {
  __turboModule: false,
};
```

## Testing Checklist

After migration:

- [ ] Basic functionality (init/start/stop/permissions)
- [ ] Adaptive batching (different intervals)
- [ ] Error handling (all error codes)
- [ ] Memory leaks (start/stop repeatedly)
- [ ] Performance (bridge overhead reduction)
- [ ] Platform-specific features (audio sources)

## Support

For migration issues or questions:

- Review this guide and TROUBLESHOOTING section
- Check React Native documentation: https://reactnative.dev/docs/the-new-architecture/landing-page
- Report bugs at: https://github.com/mybigday/react-native-audio-pcm-stream/issues
