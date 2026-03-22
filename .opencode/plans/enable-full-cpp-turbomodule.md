# Comprehensive Plan: Enable Full C++/JSI TurboModule

## Problem Analysis

**Current State**:

- ✅ Codegen error "Unrecognized generic type 'unknown'" is FIXED
- ✅ Library builds successfully with Kotlin TurboModule
- ✅ Kotlin TurboModule works on device (no .so loading error)
- ❌ C++/JSI build fails with STL configuration error

**C++ Build Errors**:

```
1. NoMatchingLibraryException: No compatible library found for //ReactAndroid/hermestooling
2. User is using a static STL but library requires a shared STL [//ReactAndroid/hermestooling]
```

**Root Causes Identified**:

### Issue 1: `target_compile_reactnative_options()` is incompatible

- The function `target_compile_reactnative_options(rnliveaudiostream_spec PRIVATE)` causes the `hermestooling` library to be required
- This is a deprecated/newer function that expects newer Gradle/CMake integration
- react-native-screens DOES NOT use this function - they link directly

### Issue 2: Incorrect linking approach

- We're linking to `ReactAndroid::reactnative`, `ReactAndroid::jsi`, `fbjni::fbjni` as if we're a full module
- We should be linking as a "spec implementation" or using different approach
- react-native-screens uses `react_codegen_${LIB_LITERAL}` pattern for codegen-generated code

### Issue 3: Missing codegen-generated files

- We're creating custom C++ implementation files (`NativeLiveAudioStreamSpec.cpp/h`)
- Should we be using codegen-generated files instead?
- Or should we be linking differently?

## Solution Strategy

### Approach 1: Use Codegen-Generated Pattern (Recommended)

**Concept**: Let React Native codegen generate the spec implementation and link to it like react-native-screens does.

**Pattern from react-native-screens**:

```cmake
set(LIB_TARGET_NAME react_codegen_rnscreens)

add_library(
  ${LIB_TARGET_NAME}
  SHARED
  ${LIB_CUSTOM_SRCS}
  ${LIB_CODEGEN_SRCS}  # Codegen-generated files
)

target_link_libraries(
  ${LIB_TARGET_NAME}
  ReactAndroid::reactnative
  ReactAndroid::jsi
  fbjni::fbjni
)
```

**Changes Needed**:

1. **Rename C++ library** in `CMakeLists.txt`:
   - From: `rnliveaudiostream_spec`
   - To: `react_codegen_RNLiveAudioStream`

2. **Include codegen-generated files**:
   - Find where codegen generates the spec .cpp files
   - Update `add_library()` to include generated sources

3. **Remove `target_compile_reactnative_options()` call**:
   - This function causes the STL issue
   - Link libraries directly without it

4. **Update library name convention**:
   - Use `react_codegen_` prefix
   - Match codegen expectations

### Approach 2: Static Library with C++ Runtime (Alternative)

**Concept**: Build as static library and use C++ runtime from React Native prefab.

**Pattern from NativeCxxModuleExample** (React Native sample):

```cmake
add_library(
  nativecxxmoduleexample
  STATIC
  ${nativecxxmoduleexample_SRC}
)

target_link_libraries(
  nativecxxmoduleexample
  fbjni
  jsi
  reactnative
)

if (TARGET react_codegen_AppSpecs)
    target_include_directories(react_codegen_AppSpecs PUBLIC .)
    target_link_libraries(nativecxxmoduleexample react_codegen_AppSpecs)
endif()
```

**Advantages**:

- Static library (no .so needed from Kotlin)
- Uses React Native's C++ runtime
- Simpler linking

**Changes Needed**:

1. **Change to STATIC library**:

   ```cmake
   add_library(
     react_codegen_RNLiveAudioStream
     STATIC
     cpp/AudioBufferManager.cpp
     cpp/NativeLiveAudioStreamSpec.cpp
   )
   ```

2. **Update library name** to match codegen pattern

3. **Conditional linking** of codegen specs if available

4. **Remove `.so` loading** from Kotlin

### Approach 3: Pure JSI Module (Simpler but less integrated)

**Concept**: Use JSI directly without TurboModule spec generation.

**Changes Needed**:

1. **Remove NativeLiveAudioStreamSpec interface dependency** from Kotlin
2. **Implement custom JSI module registration** in C++
3. **Export methods directly** via JSI
4. **Load library in C++ using JSI binding**

## Recommended Execution Order

### Step 1: Research Codegen Output Location

**Action**: Find where React Native codegen places the generated .cpp file
**Commands**:

```bash
# In consumer app after build
find ../deaf-listener -name "*RNLiveAudioStream*.cpp" 2>/dev/null

# Check codegen logs
grep -r "codegen" ../deaf-listener/android/build/reports/ 2>/dev/null
```

**Goal**: Understand codegen's expected file naming and location.

### Step 2: Try Approach 1 (Codegen Pattern)

**Modify** `android/src/main/jni/CMakeLists.txt`:

```cmake
cmake_minimum_required(VERSION 3.13)
set(CMAKE_VERBOSE_MAKEFILE ON)
set(CMAKE_CXX_STANDARD 20)

set(LIB_TARGET_NAME react_codegen_RNLiveAudioStream)

include(${REACT_ANDROID_DIR}/cmake-utils/react-native-flags.cmake)

file(GLOB LIB_CUSTOM_SRCS CONFIGURE_DEPENDS cpp/*.cpp)
file(GLOB LIB_CODEGEN_SRCS CONFIGURE_DEPENDS ${CMAKE_CURRENT_SOURCE_DIR}/../../build/generated/source/codegen/jni/*.cpp)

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

# DON'T call target_compile_reactnative_options - this causes STL issue
```

**Update Kotlin** to remove `System.loadLibrary()` call:

- Delete companion object `init` block with `loadLibrary`
- Library is loaded via prefab automatically

### Step 3: Test Build

**Clean**:

```bash
cd ../deaf-listener
rm -rf android ios
npx expo prebuild --clean
```

**Build**:

```bash
yarn expo run:android --variant debugOptimized
```

**Verify**:

- [ ] No STL errors
- [ ] C++ compiles successfully
- [ ] Library links correctly
- [ ] No .so loading errors on device

### Step 4: Debug Residual Issues

If STL error persists:

1. Check CMake error messages for exact mismatch details
2. Try adding `ANDROID_STL=c++_shared` to CMakeLists.txt
3. Verify prefab library versions match React Native version
4. Check if there's a Gradle configuration conflict

## File Changes Summary

### Files to Modify:

1. **android/src/main/jni/CMakeLists.txt** - Update CMake configuration
2. **android/src/main/java/.../RNLiveAudioStreamModule.kt** - Remove loadLibrary call
3. **android/build.gradle** - Verify C++ build is enabled (already done)

### Files to Keep:

1. **android/src/main/jni/cpp/AudioBufferManager.cpp/h** - Our C++ implementation
2. **android/src/main/jni/cpp/NativeLiveAudioStreamSpec.cpp/h** - Our spec wrapper

## Questions to Answer Before Execution:

1. **Codegen location**: Where does React Native codegen generate the spec .cpp files?
   - In `android/build/generated/source/codegen/jni/`?
   - In a different location?
   - Need to check build output

2. **Library naming**: Should we use `react_codegen_RNLiveAudioStream` pattern?
   - Matches react-native-screens approach
   - Required for proper prefab integration

3. **Hybrid approach**: Should we keep both our C++ implementation AND codegen-generated code?
   - Our AudioBufferManager does batch processing
   - Codegen generates spec implementation
   - Need to integrate them somehow

## Success Criteria

- [ ] C++ code compiles without STL errors
- [ ] Library links successfully to React Native
- [ ] No "hermestooling" library errors
- [ ] App runs on device without .so loading errors
- [ ] Audio streaming works with C++ performance
- [ ] Events are emitted from C++ via JSI

## Notes

- **STL Issue Cause**: The `target_compile_reactnative_options()` function sets compiler flags that conflict with prefab's hermestooling library
- **Workaround**: Don't call this function, or use newer CMake integration
- **Prefab**: Exposes React Native libraries as CMake targets with proper STL configuration
- **Best Practice**: Follow react-native-screens pattern for C++ TurboModules

## Risks

- Codegen might not generate files for our library if spec is incorrect
- Might need to update NativeLiveAudioStream.ts spec file
- May need to adjust TypeScript interfaces for codegen compatibility

## References

- react-native-screens CMakeLists.txt: https://github.com/software-mansion/react-native-screens/blob/main/android/src/main/jni/CMakeLists.txt
- React Native TurboModule CMake: https://github.com/facebook/react-native/blob/main/packages/react-native/ReactAndroid/src/main/jni/react/turbomodule/CMakeLists.txt
- NativeCxxModuleExample sample: https://github.com/facebook/react-native/tree/main/packages/rn-tester/NativeCxxModuleExample
