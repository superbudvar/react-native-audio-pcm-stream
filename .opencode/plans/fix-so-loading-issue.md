# Fix Plan: Resolve .so Loading Issue

**Problem**: App fails to load `librnliveaudiostream_spec.so` because C++ build is disabled

**Root Cause**: Kotlin module (line 28) calls `System.loadLibrary("rnliveaudiostream_spec")` expecting C++ library, but C++ build is commented out in `build.gradle`.

## Solution Options

### Option 1: Fix C++ Build (Recommended for Performance)

**Approach**: Re-enable and fix C++ build to get full TurboModule with JSI performance benefits.

**Steps**:

1. Uncomment `buildFeatures` and `externalNativeBuild` in `android/build.gradle`
2. Fix STL configuration by trying different CMake approaches:
   - Use `android { defaultConfig { externalNativeBuild { cmake { arguments ... } } }`
   - Or try prefab approach with `find_package` instead of manual linking
3. Test multiple configurations until C++ compiles

**Pros**: Maximum performance, JSI integration, zero bridge overhead
**Cons**: Requires debugging CMake/Gradle integration

### Option 2: Remove JSI Dependency (Simpler)

**Approach**: Modify Kotlin to be pure Kotlin TurboModule without C++ JSI layer.

**Changes needed**:

1. **Remove loadLibrary call** from `RNLiveAudioStreamModule.kt` (line 27-29):

```kotlin
// DELETE these lines:
companion object {
  const val NAME = "RNLiveAudioStream"
  const val TAG = "RNLiveAudioStream"

  init {
    System.loadLibrary("rnliveaudiostream_spec")  // REMOVE THIS LINE
  }
}
```

2. **Add NAME constant to class**:

```kotlin
class RNLiveAudioStreamModule(reactContext: ReactApplicationContext) :
    NativeLiveAudioStreamSpec(reactContext) {

  companion object {
    const val NAME = "RNLiveAudioStream"  // KEEP THIS
    const val TAG = "RNLiveAudioStream"  // KEEP THIS
    // NO init block, NO loadLibrary call
  }
```

3. **Delete C++ files**:
   - `android/src/main/jni/CMakeLists.txt`
   - `android/src/main/jni/cpp/*.cpp`
   - `android/src/main/jni/cpp/*.h`

4. **Disable C++ build in build.gradle** (already done):

```gradle
// buildFeatures {
//     prefab true
// }
// externalNativeBuild {
//     cmake {
//         path = file('src/main/jni/CMakeLists.txt')
//     }
// }
```

**Pros**: Simple, works immediately, no C++ complexity
**Cons**: No JSI performance benefits, still uses bridge for all calls

### Option 3: Use Legacy Bridge (Fallback)

**Approach**: Remove TurboModule spec dependency and use legacy React Native bridge.

**Changes needed**:

1. **Remove spec import** from Kotlin:

```kotlin
// DELETE:
import com.facebook.fbreact.specs.NativeLiveAudioStreamSpec

// Change to:
class RNLiveAudioStreamModule(reactContext: ReactApplicationContext) :
    ReactContextBaseJavaModule() {
```

2. **Remove React plugin application** from build.gradle:

```gradle
// DELETE:
if (isNewArchitectureEnabled()) {
    apply plugin: 'com.facebook.react'
}
```

3. **Keep legacy bridge methods** (already implemented)

**Pros**: Simple, backward compatible
**Cons**: No TurboModule benefits, deprecated approach

## Decision Criteria

**Choose Option 1** if:

- Maximum performance is required for real-time audio
- You want JSI integration
- Willing to debug CMake/Gradle issues

**Choose Option 2** if:

- Performance is acceptable with bridge
- Want simpler architecture
- Don't need C++ complexity
- Quick fix needed

**Choose Option 3** if:

- Need immediate working solution
- Can accept deprecated architecture
- Backward compatibility is priority

## Recommendation

**Start with Option 2** (Pure Kotlin TurboModule):

- Immediate fix
- Still uses TurboModule infrastructure
- Can add C++ later if needed
- Lower complexity

**Later add Option 1** (C++ JSI) for performance:

- Only if bridge overhead is a bottleneck
- After more debugging time available
- When CMake/Gradle integration is clearer

## Testing

After applying fix:

1. **Clean build**:

```bash
cd android
./gradlew clean
```

2. **Rebuild library**:

```bash
cd ../deaf-listener
rm -rf android ios
npx expo prebuild --clean
```

3. **Build app**:

```bash
yarn expo run:android --variant debugOptimized
```

4. **Test on device**:

- Verify no .so loading errors
- Test audio streaming
- Check performance

## Files to Modify

**For Option 2 (Recommended)**:

- `android/src/main/java/.../RNLiveAudioStreamModule.kt` - Remove loadLibrary call
- `android/build.gradle` - Keep C++ disabled
- Optionally delete: `android/src/main/jni/` directory

**For Option 1**:

- `android/build.gradle` - Uncomment C++ build
- `android/src/main/jni/CMakeLists.txt` - Try different configurations
