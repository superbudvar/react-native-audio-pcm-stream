# React Native Audio PCM Stream - Improvement Plan

## Current Status

### C++/JSI TurboModule - BUILD SUCCESSFUL ✅

Native C++ code now compiles successfully for all architectures following react-native-reanimated's CMake pattern.

**Build Output:**

- `librnliveaudiostream.so` compiled for arm64-v8a, armeabi-v7a, x86, x86_64
- Codegen generates Java/Kotlin specs from TypeScript interface
- Proper prefab integration with React Native's CMake system

### Remaining: Module Integration

- Kotlin implementation extending `NativeLiveAudioStreamSpec`
- Package registration in `RNAudioPcmStreamPackage`
- AAR bundling configuration

---

## Project Context

This is a React Native native module for streaming live audio PCM data. Target use cases:

- Voice recognition/transcribing
- Noise monitoring (e.g., airport announcements)
- Real-time audio analysis
- Audio streaming applications

---

## Implementation Phases

### Phase 1-3: ✅ COMPLETED

- Thread/memory leaks fixed
- Promise-based API implemented
- Adaptive event batching working
- Type safety improved
- Documentation updated

### Phase 4: C++ TurboModule 🔄 IN PROGRESS

#### 4.1 TurboModule (New Architecture) ✅ BUILD WORKS

**Completed:**

- ✅ C++ native library builds successfully
- ✅ Codegen generates specs from TypeScript
- ✅ CMake uses react-native-reanimated pattern
- ✅ STL conflict resolved with `-DANDROID_STL=c++_shared`
- ✅ Codegen sources included directly (not as OBJECT library link)

**Files Created/Updated:**

- `NativeLiveAudioStream.ts` - TypeScript TurboModule spec
- `android/build.gradle` - Prefab + cmake configuration
- `android/src/main/jni/CMakeLists.txt` - C++ build (reanimated pattern)
- `android/src/main/AndroidManifest.xml` - RECORD_AUDIO permission
- `android/src/main/jni/cpp/AudioBufferManager.cpp` - C++ audio buffering
- `android/src/main/java/com/fugood/rnaudiopcm/RNAudioPcmStreamPackage.kt` - ReactPackage

**Build Commands:**

```bash
cd deaf-listener/android
./gradlew :fugood_react-native-audio-pcm-stream:generateCodegenArtifactsFromSchema
./gradlew :fugood_react-native-audio-pcm-stream:externalNativeBuildDebug
```

**Pending:**

- [ ] Kotlin module implementation extending `NativeLiveAudioStreamSpec`
- [ ] Register module in `RNAudioPcmStreamPackage.createNativeModules()`
- [ ] Fix AAR bundling Gradle configuration
- [ ] Test integration with app

#### 4.2 Automated Tests - TODO

```
__tests__/
├── jest/
│   ├── api.test.ts
│   └── batching.test.ts
├── android/src/test/
│   └── RNLiveAudioStreamModuleTest.kt
└── ios/
    └── RNLiveAudioStreamTests/
```

#### 4.3 Performance Monitoring - TODO

- Track buffer processing times
- Track event emission rate
- Expose metrics via debug API

#### 4.4 Web Platform Support - TODO

- Web Audio API implementation
- Browser permission handling

---

## CMake Pattern (Based on react-native-reanimated)

```cmake
include("${REACT_NATIVE_DIR}/ReactAndroid/cmake-utils/folly-flags.cmake")
add_compile_options(${folly_FLAGS})

find_package(fbjni REQUIRED CONFIG)
find_package(ReactAndroid REQUIRED CONFIG)

file(GLOB LIB_CODEGEN_SRCS CONFIGURE_DEPENDS
  ${CMAKE_CURRENT_SOURCE_DIR}/../../build/generated/source/codegen/jni/*.cpp
  ...)

add_library(rnliveaudiostream SHARED ${LIB_CUSTOM_SRCS} ${LIB_CODEGEN_SRCS})

target_link_libraries(rnliveaudiostream
  log ReactAndroid::jsi fbjni::fbjni android
  ReactAndroid::reactnative)
```

## build.gradle Key Configuration

```gradle
buildFeatures {
    prefab true
    prefabPublishing true
}

defaultConfig {
    externalNativeBuild {
        cmake {
            arguments "-DANDROID_STL=c++_shared",
                    "-DREACT_NATIVE_DIR=${reactNativeRootDir.path}"
        }
    }
}

packagingOptions {
    excludes = ["**/libhermestooling.so", "**/libhermes*.so", ...]
}
```

---

## Testing Checklist

After each implementation:

1. Manual tests on Android device
2. Manual tests on iOS device
3. Error scenarios (permission denied, invalid params)
4. Memory leaks (start/stop repeatedly)
5. Performance with long recordings (10+ minutes)

---

## Migration Notes

### Breaking Changes in v1.3.0

- API is now Promise-based (init, start, stop return `Promise<void>`)
- Removed `hasPermission()` method (use `checkPermission()`)
- Adaptive batching enabled by default (50ms)

### Future (v2.0.0)

- Native module files migrated to Kotlin/Swift
- New Architecture opt-in available
- Breaking changes documented in MIGRATION.md
