# Plan: Enable C++/JSI TurboModule Support

**Goal**: Fix "Unrecognized generic type 'unknown'" codegen error and enable full C++/JSI TurboModule implementation

**Date**: 2025-03-22
**Status**: Ready for execution

---

## Problem Summary

When running `yarn expo run:android`, codegen fails with:

```
UnsupportedGenericParserError: Module NativeDOM: Unrecognized generic type 'unknown' in NativeModule spec.
Source: node_modules/react-native/src/private/webapis/dom/nodes/specs/NativeDOM.js
```

**Root Cause**: Library has outdated `react-native-codegen: ^0.70.7` devDependency which doesn't support the `unknown` type annotation. Modern React Native versions bundle codegen internally, making the separate dependency obsolete.

---

## Solution Overview

1. Remove outdated `react-native-codegen` dependency
2. Update React Native devDependency to 0.81.5 (match consumer app)
3. Fix duplicate namespace in build.gradle
4. Re-enable C++/JSI build configuration
5. Clean and reinstall dependencies
6. Verify build and functionality

---

## Detailed Steps

### Step 1: Update package.json

**File**: `package.json`

**Remove** from `devDependencies`:

```json
"react-native-codegen": "^0.70.7"
```

**Add** to `devDependencies`:

```json
"react-native": "0.81.5"
```

**Result** (lines 28-35):

```json
  "devDependencies": {
    "@react-native-community/cli": "^20.1.2",
    "babel-eslint": "^8.0.0",
    "eslint": "^8.0.0",
    "eslint-plugin-prettier": "^5.0.0",
    "prettier": "^3.0.0",
    "react-native": "0.81.5"
  },
```

---

### Step 2: Fix Duplicate namespace in build.gradle

**File**: `android/build.gradle`

**Remove** line 33 (duplicate):

```gradle
namespace "com.imxiqi.rnliveaudiostream"
```

**Result** (line 32 only):

```gradle
android {
    namespace "com.imxiqi.rnliveaudiostream"
    compileSdkVersion safeExtGet("compileSdkVersion", DEFAULT_COMPILE_SDK_VERSION)
    ...
```

---

### Step 3: Re-enable C++/JSI Build Configuration

**File**: `android/build.gradle`

**Uncomment** lines 53-62:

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

**Remove** comment lines 53 and 58:

```gradle
// Temporarily disabled C++/JSI - using Kotlin module only for now
```

---

### Step 4: Clean and Reinstall Dependencies

```bash
# Remove old dependencies
rm -rf node_modules package-lock.json

# Reinstall with new React Native version
yarn install
```

**Expected output**: Install React Native 0.81.5 with bundled codegen 0.81.5, no separate react-native-codegen package.

---

### Step 5: Clean Consumer App Build

```bash
cd ../deaf-listener

# Clean prebuilt native code
rm -rf android ios

# Regenerate with new library version
npx expo prebuild --clean
```

---

### Step 6: Build and Test Android

```bash
yarn expo run:android --variant debugOptimized
```

**Expected result**: Build succeeds without codegen errors.

---

### Step 7: Verify Functionality

Test the library with consumer app:

```javascript
import LiveAudioStream from "@fugood/react-native-audio-pcm-stream";

// Test initialization
await LiveAudioStream.init({
  sampleRate: 44100,
  channels: 1,
  bitsPerSample: 16,
  bufferSize: 4096,
});

// Test permissions
const granted = await LiveAudioStream.checkPermission();
console.log("Permission granted:", granted);

// Test audio streaming
LiveAudioStream.addListener("data", (data) => {
  console.log("Audio data received:", data.length);
});

await LiveAudioStream.start();

// ... let it run for 5 seconds ...
await new Promise((resolve) => setTimeout(resolve, 5000));

await LiveAudioStream.stop();
```

**Verify**:

- [ ] Init, start, stop operations complete without errors
- [ ] Audio data events arrive at expected rate (~20-100 events/sec with batching)
- [ ] No "Unrecognized generic type" errors in build logs
- [ ] C++ module compiles and links successfully
- [ ] Runtime behavior matches previous Kotlin-only implementation

---

## Files Modified

1. `package.json` - Remove outdated codegen, add React Native 0.81.5
2. `android/build.gradle` - Remove duplicate namespace, enable C++/JSI build

## Files Unaffected (Already Correct)

- `android/src/main/jni/CMakeLists.txt` - Correct React Native C++ patterns
- `android/src/main/jni/cpp/*.cpp` - C++ implementation files
- `android/src/main/java/.../RNLiveAudioStreamModule.kt` - Kotlin module

---

## Rollback Plan

If issues occur after changes:

1. Restore original `package.json`:

   ```bash
   git checkout package.json
   ```

2. Restore original `android/build.gradle`:

   ```bash
   git checkout android/build.gradle
   ```

3. Reinstall dependencies:

   ```bash
   rm -rf node_modules package-lock.json
   yarn install
   ```

4. Clean consumer app:
   ```bash
   cd ../deaf-listener
   npx expo prebuild --clean
   ```

---

## Expected Results

**Build Output**:

- No `UnsupportedGenericParserError` messages
- CMake compilation succeeds for `rnliveaudiostream_spec`
- Gradle build completes successfully

**Runtime Behavior**:

- Audio streaming works with C++ buffer management
- Base64 encoding performed in C++ for zero bridge overhead
- Adaptive batching in C++ for optimal performance
- Events emitted via JSI (direct C++ to JS)

**Performance Improvements**:

- Reduced bridge overhead from C++ to JS direct calls
- Faster base64 encoding in C++ (bit manipulation vs std::string)
- Lower latency audio streaming for real-time applications

---

## Additional Notes

**Why React Native 0.81.5?**

- Matches consumer app version exactly
- Avoids version mismatches during builds
- Consumer app already uses 0.81.5 successfully
- Library's peerDependencies supports `>=0.60.0`, so no breaking changes

**Why remove `react-native-codegen`?**

- React Native 0.81+ bundles codegen internally
- Separate `^0.70.7` dependency is outdated (from 2022)
- Old codegen doesn't support TypeScript/Flow `unknown` type
- Modern codegen (0.81.5) properly handles `unknown` type

**C++ Implementation Details**:

- AudioRecord remains in Kotlin (tested, reliable)
- Buffer processing moved to C++ (performance optimization)
- JSI integration for zero bridge overhead
- Event emission from C++ directly to JavaScript
