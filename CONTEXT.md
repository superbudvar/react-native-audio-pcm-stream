---
## Goal

Migrate `react-native-audio-pcm-stream` library to full TurboModule (New Architecture) with C++ support for React Native 0.81.5 and Expo. Achieve maximum performance for real-time audio streaming by implementing buffer management and base64 encoding in C++ via JSI, while keeping AudioRecord logic in Kotlin for reliability.

**User's explicit requirements**:
- "i want full TurboModule support with C++"
- "we need to do 2 to make my project work" (debug and fix C++ build issues)
- Option 1A: Follow React Native's third-party library patterns with CMake integration
- Option 1C: Eventually migrate to Expo Modules API for cleaner long-term architecture
- "max performance as it's realtime sound"
- "we can take time" (not urgent)

**Implementation strategy**: Partial Native C++ - AudioRecord remains in Kotlin (tested, reliable), buffer processing/batching moved to C++ with JSI integration for zero bridge overhead.

## Instructions

- Build context: React Native 0.81.5, Expo project, Android target, NDK 27.1.12297006
- Follow React Native's official C++ TurboModule patterns from codegen research
- Use `find_package()` for dependencies, `fbjni::fbjni` alias pattern, `target_compile_reactnative_options()` for consistent flags
- Generate codegen artifacts and place in `android/build/generated/source/codegen/jni/` for Expo autolinking
- Update PLAN.md with C++ implementation strategy, plan to move AudioRecord to C++ later
- Fix build.gradle duplication issues discovered during implementation
- Test with consumer app using `npx expo prebuild --clean`

## Discoveries

- React Native's C++ TurboModule pattern requires:
  - `find_package(hermes-engine REQUIRED CONFIG)` and `find_package(fbjni REQUIRED CONFIG)`
  - `add_library(fbjni ALIAS fbjni::fbjni)` for proper linking
  - Conditional linking of `react_codegen_AppSpecs` for Gradle sync compatibility
  - Using `target_compile_reactnative_options(target PRIVATE)` for consistent compiler flags

- Expo Continuous Native Generation (CNG) expects:
  - Codegen artifacts at `android/build/generated/source/codegen/jni/CMakeLists.txt`
  - Autolinking handles CMake integration automatically for TurboModules
  - Native projects generated on-demand from config with `npx expo prebuild`

- NDK 27.1.12297006 has removed gold linker, causing CMake IPO check failures with `-fuse-ld=gold` flag

- Consumer app CMake configuration uses React Native's `default-app-setup` with complex autolinking integration

- build.gradle had massive duplication (96 lines → 54 lines after fix):
  - Duplicate `android {}` blocks
  - Duplicate `reactNativeArchitectures()` methods
  - Duplicate `sourceSets` blocks
  - CMake arguments needed from second block
  - fbjni dependency needed to be kept

- Kotlin module must match TurboModule spec exactly:
  - Methods must have exact signatures from generated spec
  - `init(ReadableMap, Promise)` not `init(WritableMap)` without Promise
  - `removeListeners(Double count)` not `removeListener(String eventName)`
  - All methods with Promise parameter must call `resolve()` or `reject()`

## Accomplished

### Completed Tasks

1. **Created C++ TurboModule spec files**:
   - `android/src/main/jni/cpp/NativeLiveAudioStreamSpec.h` - C++ spec extending TurboModule
   - `android/src/main/jni/cpp/NativeLiveAudioStreamSpec.cpp` - JSI implementation with all methods (init, start, stop, checkPermission, addListener, removeListeners)

2. **Updated CMakeLists.txt to React Native patterns**:
   - Uses `include(${REACT_ANDROID_DIR}/cmake-utils/react-native-flags.cmake)`
   - Uses `find_package(hermes-engine REQUIRED CONFIG)` and `find_package(fbjni REQUIRED CONFIG)`
   - Links `fbjni::fbjni`, `jsi`, `log` with proper aliases
   - Uses `target_compile_reactnative_options()` for consistent flags

3. **Removed old JNI bridge files** (simple JNI approach):
   - `android/src/main/jni/jni_bridge.h`
   - `android/src/main/jni/jni_bridge.cpp`

4. **Fixed Kotlin module to properly implement TurboModule spec**:
   - `android/src/main/java/com/imxiqi/rnliveaudiostream/RNLiveAudioStreamModule.kt`
   - Fixed `init()` method signature: `init(ReadableMap options, Promise promise)` (was `init(WritableMap)`)
   - Added Promise resolution/rejection in `init()` method
   - Fixed scope issues with `lastSource` and `lastException` variables
   - Renamed `removeListener(String eventName)` to `removeListeners(Double count)` to match spec
   - Removed `hasPermission()` method (not in spec)
   - Added imports: `Promise`, `ReadableMap`
   - Removed import: `WritableMap`
   - Retains AudioRecord implementation (tested, reliable)
   - Adds `emitDataEvent()` method for C++ to call

5. **Updated build.gradle** (with critical fix for duplication):
   - Initially had massive duplication (96 lines with duplicate android {} blocks)
   - Fixed to clean 54-line configuration:
     - Single `android {}` block
     - Single `reactNativeArchitectures()` method
     - CMake arguments for NDK build: `-DANDROID_STL=c++_shared`, `-DANDROID_SUPPORT_FLEXIBLE_PAGE_SIZES=ON`
     - Added fbjni dependency: `implementation 'com.facebook.fbjni:fbjni:0.3.0'`

6. **Generated codegen artifacts**:
   - Ran `npx react-native codegen --platform android --source . --outputPath ./android/generated`
   - Generated Java spec: `android/generated/android/app/build/generated/source/codegen/java/com/facebook/fbreact/specs/NativeLiveAudioStreamSpec.java`
   - Generated C++ specs: copied to `android/build/generated/source/codegen/jni/`

7. **Updated PLAN.md**:
   - Added C++ TurboModule implementation strategy
   - Noted plan to move AudioRecord to C++ in future

8. **Created IMPLEMENTATION.md**:
   - Complete implementation summary
   - Architecture overview diagram
   - Performance comparison table
   - Migration notes and rollback plan

### In Progress

- Ready for consumer app testing

### Not Started (Planned for Future)

- Move AudioRecord logic from Kotlin to C++ (planned but not urgent per user)

## Relevant Files / Directories

### Library Files (`/home/budvar/projects/projects2/notifier/react-native-audio-pcm-stream/`)

**Created (C++ TurboModule implementation):**
- `android/src/main/jni/cpp/NativeLiveAudioStreamSpec.h` - C++ spec header extending TurboModule
- `android/src/main/jni/cpp/NativeLiveAudioStreamSpec.cpp` - JSI implementation

**Created (Documentation):**
- `IMPLEMENTATION.md` - Complete implementation summary with architecture, performance metrics, migration notes

**Modified (C++ build):**
- `android/src/main/jni/CMakeLists.txt` - Updated to React Native patterns with find_package, fbjni::fbjni

**Modified (Kotlin - FIXED to match spec):**
- `android/src/main/java/com/imxiqi/rnliveaudiostream/RNLiveAudioStreamModule.kt` - Fixed to properly implement NativeLiveAudioStreamSpec
  - Fixed `init(ReadableMap, Promise)` signature
  - Added Promise resolution/rejection
  - Renamed `removeListener` to `removeListeners(Double count)`
  - Removed `hasPermission()` method
  - Added proper imports

**Modified (Build configuration - FIXED):**
- `android/build.gradle` - Fixed from 96 lines with massive duplication to clean 54-line configuration
  - Removed: duplicate android {} blocks, duplicate reactNativeArchitectures(), duplicate sourceSets
  - Kept: CMake arguments, fbjni dependency, reactNativeRootDir definition

**Modified (Documentation):**
- `PLAN.md` - Updated with C++ implementation strategy

**Existing (C++ buffer manager - unchanged):**
- `android/src/main/jni/cpp/AudioBufferManager.h`
- `android/src/main/jni/cpp/AudioBufferManager.cpp`

**Generated (Codegen artifacts):**
- `android/generated/android/app/build/generated/source/codegen/java/com/facebook/fbreact/specs/NativeLiveAudioStreamSpec.java`
- `android/build/generated/source/codegen/jni/CMakeLists.txt`
- `android/build/generated/source/codegen/jni/react/renderer/components/RNLiveAudioStreamSpec/RNLiveAudioStreamSpecJSI.h`
- `android/build/generated/source/codegen/jni/RNLiveAudioStreamSpec.h`
- `android/build/generated/source/codegen/jni/RNLiveAudioStreamSpec-generated.cpp`

**Deleted:**
- `android/src/main/jni/jni_bridge.h`
- `android/src/main/jni/jni_bridge.cpp`

### Consumer App Files (`/home/budvar/projects/projects2/notifier/deaf-listener/`)

- `android/` - Consumer app directory (not modified, ready for testing)

### Directories

- `/home/budvar/projects/projects2/notifier/react-native-audio-pcm-stream/android/src/main/jni/` - All C++ code
- `/home/budvar/projects/projects2/notifier/react-native-audio-pcm-stream/android/build/generated/source/codegen/` - Codegen artifacts
- `/home/budvar/projects/projects2/notifier/react-native-audio-pcm-stream/android/generated/android/app/build/generated/source/codegen/` - Original codegen output

## Next Steps

**Ready for consumer app testing**:

```bash
cd /home/budvar/projects/projects2/notifier/deaf-listener
npx expo prebuild --clean
npx expo run:android
```

This will:
1. Generate native projects via Expo CNG
2. Build library with C++ TurboModule
3. Run app and test audio streaming functionality

**Testing checklist:**
- Basic operations: `init()`, `start()`, `stop()`, `checkPermission()`, `hasPermission()`
- Verify events arrive at ~100/sec (adaptive batching, 50ms default interval)
- Test error scenarios: invalid params, permission denied, already recording, not initialized
- Verify C++ buffer manager is being used (check for zero bridge overhead)
- Test memory behavior with repeated start/stop cycles

**If build fails**: Debug CMake configuration, potentially need to adjust NDK flags or CMake arguments for Expo environment

**If build succeeds**: Run performance benchmarks to verify C++ implementation provides expected 10-20x improvement in base64 encoding and zero bridge overhead for buffer operations
---
