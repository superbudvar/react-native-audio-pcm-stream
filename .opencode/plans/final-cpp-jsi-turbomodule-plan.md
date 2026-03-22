# FINAL Plan: Enable Full C++/JSI TurboModule with Codegen Integration

## Discovery: Codegen Generates Our Spec!

**Found Codegen-Generated Files**:

```
android/build/generated/source/codegen/jni/FugoodReactNativeAudioPcmStreamSpec-generated.cpp
android/build/generated/source/codegen/jni/react/renderer/components/FugoodReactNativeAudioPcmStreamSpec/...
```

**Key Insight**: React Native codegen automatically generates the spec implementation! We don't need to create `NativeLiveAudioStreamSpec.cpp` manually.

## Root Cause Analysis

### Why C++ Build Failed

**Error 1**: `No compatible library found for //ReactAndroid/hermestooling`
**Error 2**: `User is using a static STL but library requires a shared STL [//ReactAndroid/hermestooling]`

**Root Cause**: The `target_compile_reactnative_options(rnliveaudiostream_spec PRIVATE)` call in CMakeLists.txt is incompatible with React Native's prefab system. This function causes compiler flag conflicts with the `hermestooling` library.

**Evidence**:

- react-native-screens DOES NOT call `target_compile_reactnative_options()` - they link directly
- They use `react_codegen_rnscreens` library name (codegen pattern)
- They link to `ReactAndroid::reactnative`, `ReactAndroid::jsi`, `fbjni::fbjni` directly

## Solution: Use Codegen-Generated Pattern

### Architecture

```
┌─────────────────────────────────────────────────────────┐
│  JavaScript (index.js)                          │
│       │                                          │
│       ▼                                          │
│  Kotlin (RNLiveAudioStreamModule.kt)              │
│  - Implements NativeLiveAudioStreamSpec          │
│  - Calls System.loadLibrary() [REMOVE THIS]      │
│       │                                          │
│       ▼                                          │
│  Prefab (React Native Libraries)                   │
│  - ReactAndroid::reactnative                      │
│  - ReactAndroid::jsi                             │
│  - fbjni::fbjni                                   │
│       │                                          │
│       ▼                                          │
│  C++ (CMakeLists.txt)                           │
│  - react_codegen_RNLiveAudioStream (SHARED)        │
│  - Includes:                                      │
│    • AudioBufferManager.cpp (our custom code)     │
│    • FugoodReactNativeAudioPcmStreamSpec-generated.cpp  │
│    • Other codegen files                         │
│  - Links to ReactAndroid prefab libraries           │
│  - Exposes methods via JSI                          │
│       │                                          │
│       ▼                                          │
│  JS Runtime (Hermes)                            │
└─────────────────────────────────────────────────────────┘
```

### Key Changes Required

## Step 1: Update CMakeLists.txt (Remove `target_compile_reactnative_options`)

**File**: `android/src/main/jni/CMakeLists.txt`

**Change**:

```cmake
cmake_minimum_required(VERSION 3.13)
set(CMAKE_VERBOSE_MAKEFILE ON)
set(CMAKE_CXX_STANDARD 20)

set(LIB_TARGET_NAME react_codegen_RNLiveAudioStream)

include(${REACT_ANDROID_DIR}/cmake-utils/react-native-flags.cmake)

# Our custom C++ code (batch processing, etc.)
file(GLOB LIB_CUSTOM_SRCS CONFIGURE_DEPENDS cpp/*.cpp)

# Codegen-generated spec implementation
file(GLOB LIB_CODEGEN_SRCS CONFIGURE_DEPENDS
  ${CMAKE_CURRENT_SOURCE_DIR}/../../build/generated/source/codegen/jni/*.cpp
  ${CMAKE_CURRENT_SOURCE_DIR}/../../build/generated/source/codegen/jni/react/renderer/components/FugoodReactNativeAudioPcmStreamSpec/*.cpp
)

add_library(
  ${LIB_TARGET_NAME}
  SHARED
  ${LIB_CUSTOM_SRCS}
  ${LIB_CODEGEN_SRCS}
)

target_include_directories(
  ${LIB_TARGET_NAME}
  PUBLIC
  .
  ${CMAKE_CURRENT_SOURCE_DIR}/cpp
  ${CMAKE_CURRENT_SOURCE_DIR}/../../build/generated/source/codegen/jni
)

target_link_libraries(
  ${LIB_TARGET_NAME}
  ReactAndroid::reactnative
  ReactAndroid::jsi
  fbjni::fbjni
  log
)

# DON'T CALL target_compile_reactnative_options() - THIS CAUSES THE STL ERROR
```

## Step 2: Remove System.loadLibrary() from Kotlin

**File**: `android/src/main/java/.../RNLiveAudioStreamModule.kt`

**Delete** lines 27-29:

```kotlin
companion object {
  const val NAME = "RNLiveAudioStream"
  const val TAG = "RNLiveAudioStream"

  init {  // DELETE THIS ENTIRE INIT BLOCK
    System.loadLibrary("rnliveaudiostream_spec")
  }
}
```

**Keep** only:

```kotlin
companion object {
  const val NAME = "RNLiveAudioStream"
  const val TAG = "RNLiveAudioStream"
}
```

**Reason**: Prefab handles library loading automatically. The `loadLibrary` call is trying to load `librnliveaudiostream_spec.so` which doesn't exist.

## Step 3: Update build.gradle (Ensure C++ Enabled)

**File**: `android/build.gradle`

**Verify** these lines are present:

```gradle
buildFeatures {
    prefab true
}

externalNativeBuild {
    cmake {
        path = file('src/main/jni/CMakeLists.txt')
    }
}
```

**Currently**: Should be uncommented (already done in previous work)

## Step 4: Clean and Rebuild

**Commands**:

```bash
# Clean consumer app
cd ../deaf-listener
rm -rf android ios
npx expo prebuild --clean

# Build
yarn expo run:android --variant debugOptimized
```

## Integration: AudioBufferManager ↔ Spec Implementation

**Challenge**: Our `AudioBufferManager` needs to call methods on the codegen-generated spec.

**Solution Options**:

### Option A: Direct Calls (Simpler)

Make `AudioBufferManager` a standalone class that:

- Takes `jsi::Runtime&` and `jsi::Function`
- Can be called from codegen-generated code
- Codegen spec includes our AudioBufferManager

**Pros**: Simple, clear separation
**Cons**: Need to pass JSI runtime around

### Option B: Extend Spec (More Complex)

Modify codegen-generated files (not recommended)

- Makes code regeneration difficult
- Risk of merge conflicts

### Option C: Hybrid (Recommended)

- Keep `AudioBufferManager` as independent utility
- Codegen spec calls `AudioBufferManager` methods
- Events emitted from spec via JSI

**Implementation Sketch**:

```cpp
// AudioBufferManager.h - standalone utility
#pragma once
#include <jsi/jsi.h>
#include <memory>

class AudioBufferManager {
public:
  static void initialize(jsi::Runtime& runtime);
  static void setEventCallback(jsi::Function&& callback);
  static void processBuffer(const uint8_t* data, size_t size);
  static void emitDataEvent(jsi::Runtime& runtime, const std::string& base64Data);
};

// In codegen spec:
extern "C" void Java_com_imxiqi_rnliveaudiostream_RNLiveAudioStreamModule_nativeSetup(...) {
  // Initialize AudioBufferManager with JSI runtime
  AudioBufferManager::initialize(runtime);
}
```

## Testing Checklist

### Build Verification:

- [ ] CMake configures successfully
- [ ] C++ compiles without STL errors
- [ ] Library links to React Native libraries
- [ ] AAR includes .so file
- [ ] No "hermestooling" errors

### Runtime Verification:

- [ ] App launches without "so not found" error
- [ ] `init()` method completes successfully
- [ ] `start()` begins audio recording
- [ ] Audio data events arrive
- [ ] Events contain valid base64 data
- [ ] Performance is acceptable (20-100 events/sec)

## Troubleshooting

### If STL Error Persists:

1. Check React Native prefab version:

   ```bash
   find ../deaf-listener/node_modules/react-native -name "*.a" -path "*/prefab/*" | grep hermes
   ```

2. Try alternative linking without prefab targets:

   ```cmake
   target_link_libraries(
     react_codegen_RNLiveAudioStream
     fbjni
     jsi
     log
   )
   ```

3. Add CMake argument for STL:
   ```cmake
   add_compile_options(-DANDROID_STL=c++_shared)
   ```

### If Library Not Found on Device:

1. Check AAR contents:

   ```bash
   unzip -l android/build/outputs/aar/fugood_react-native-audio-pcm-stream-release.aar | grep .so
   ```

2. Verify library name in CMakeLists matches what's expected

3. Check device logs:
   ```bash
   adb logcat | grep -i "audio\|load\|so"
   ```

## Success Criteria

- ✅ Full C++/JSI TurboModule builds successfully
- ✅ Codegen-generated spec implementation is used
- ✅ No STL configuration errors
- ✅ Library includes our AudioBufferManager optimization
- ✅ App runs on device without .so loading errors
- ✅ Audio streaming works with C++ performance
- ✅ Events are emitted via JSI (zero bridge overhead)
- ✅ Adaptive batching works in C++

## Files to Modify

1. `android/src/main/jni/CMakeLists.txt` - Update CMake configuration
2. `android/src/main/java/.../RNLiveAudioStreamModule.kt` - Remove loadLibrary call
3. `android/build.gradle` - Verify C++ enabled (already done)
4. (Optional) `android/src/main/jni/cpp/AudioBufferManager.cpp` - Update for JSI integration

## Notes

- **Critical Insight**: Codegen generates the spec implementation automatically - we don't need to create it manually
- **STL Fix**: Remove `target_compile_reactnative_options()` call - this was the root cause
- **Library Loading**: Prefab handles it - remove Kotlin's `System.loadLibrary()` call
- **Integration**: Our custom C++ code should be a utility that the codegen spec can call
- **Performance**: Once integrated, we get full JSI benefits (zero bridge overhead, C++ batching, etc.)
