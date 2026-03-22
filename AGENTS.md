# AGENTS.md

This file contains project-specific guidelines for agentic coding assistants working on this React Native audio PCM streaming library.

## Build & Development Commands

**Installation & Setup:**

```bash
yarn install
cd ios && pod install && cd ..
```

**Android Build:**

```bash
cd android && ./gradlew build
```

**iOS Build:**

```bash
cd ios && xcodebuild -workspace .xcworkspace -scheme [Scheme] build
```

**Linting/Formatting:**

- ESLint and Prettier are dev dependencies but no scripts are configured
- Run manually: `eslint .` or `prettier --write .`
- For running specific files: `eslint path/to/file.js`

**Testing:**

- This project has no automated tests configured
- Use React Native testing utilities when adding tests:
  - iOS: Xcode unit tests
  - Android: JUnit tests in `android/src/test/`
  - JavaScript: Jest (if configured)

## Code Style Guidelines

### JavaScript / TypeScript

- **Module system:** CommonJS (`require`/`module.exports`)
- **Naming:** camelCase for functions/variables, PascalCase for classes/interfaces
- **Imports:** Group and organize at top of file
- **Error handling:** Use `throw new Error()` with descriptive messages
- **No semicolons** except for import statements (except import statements in TypeScript)
- **Event handling:** Use `NativeEventEmitter` for native events
- **TypeScript:** Use interfaces for type definitions with JSDoc comments for documentation

### Java (Android)

- **Indentation:** 4 spaces
- **Naming:** camelCase for variables/methods, PascalCase for classes
- **Constants:** SCREAMING_SNAKE_CASE with descriptive names
- **Imports:** Organize by standard library, third-party, then React Native
- **Logging:** Use `Log.d()`, `Log.i()`, `Log.w()`, `Log.e()` with module name prefix
- **React Native:** Annotate native methods with `@ReactMethod`, override with `@Override`
- **Error handling:** Try-catch for native code, Promise rejection for JS bridge
- **Module structure:** Extend `ReactContextBaseJavaModule`, implement `getName()` method
- **Package:** All native code in `com.imxiqi.rnliveaudiostream` package

### Objective-C (iOS)

- **Indentation:** 4 spaces
- **Naming:** camelCase for methods/variables, PascalCase for classes
- **Instance variables:** Prefix with underscore (`_variableName`)
- **Exports:** Use `RCT_EXPORT_MODULE()` and `RCT_EXPORT_METHOD()`
- **Logging:** Use `RCTLogInfo()` or `RCTLog()` with module name prefix in brackets
- **Memory:** Follow ARC rules, manual memory management for AudioQueue
- **Events:** Extend `RCTEventEmitter`, implement `supportedEvents` method

### Audio-Specific Guidelines

- **Android:** Use AudioRecord with fallback audio sources (VOICE_RECOGNITION > MIC > DEFAULT > CAMCORDER)
- **iOS:** Use AudioQueue with proper AVAudioSession configuration
- **Data format:** PCM audio, base64-encoded for bridge
- **Buffer management:** Skip first 2 buffers to eliminate "click sound"
- **Permissions:** Check RECORD_AUDIO before initializing, use `checkPermission()`
- **Error messages:** Include technical details (sample rate, channels, format, audio sources tried)
- **Event Batching:** Adaptive batching reduces bridge overhead from ~215 to 10-100 events/second
  - Default 50ms batch interval (20 events/sec)
  - Set `eventBatchInterval: 0` to disable batching
  - Adaptive algorithm adjusts based on JS thread performance
  - Batch encoding on background thread to avoid blocking audio

### General Principles

- **Minimal comments:** Only explain complex logic or non-obvious behavior
- **Platform code:** Keep native code idiomatic to the platform language
- **Type safety:** Use TypeScript definitions for JavaScript API (see `index.d.ts`)
- **API consistency:** Match existing patterns: `init(options)`, `start()`, `stop()`, `checkPermission()`, `hasPermission()`
- **Event naming:** Use lowercase event names (e.g., `"data"`)
- **Version compatibility:** Supports React Native >=0.60.0, Android min SDK 16, iOS 8.0+
- **Namespace:** Android module uses `RNLiveAudioStream` as the module name

### React Native Bridge Conventions

- Use `ReadableMap` for passing options to native code
- Use `Promise` for async methods that return values (init, start, stop, checkPermission)
- Use `DeviceEventManagerModule.RCTDeviceEventEmitter` for native-to-JS events
- Clean up resources in `stop()`/`dealloc`/`onCatalystInstanceDestroy()` methods
- Handle null checks for native module availability
- Emit events with base64-encoded strings for binary data

### API Changes (Breaking in v1.3.0+)

The following API methods now return `Promise`:

- `init(options)` → `Promise<void>`
- `start()` → `Promise<void>`
- `stop()` → `Promise<void>`

Previously these methods returned `void`. Update your code to use `await` or `.then()/.catch()`:

```javascript
// Before
LiveAudioStream.init(options);
LiveAudioStream.start();

// After (recommended)
try {
  await LiveAudioStream.init(options);
  await LiveAudioStream.start();
  // ... use audio data
  await LiveAudioStream.stop();
} catch (error) {
  console.error("Audio stream error:", error);
}
```

The `hasPermission()` method has been removed. Use `checkPermission()` instead (same functionality).

### File Organization

- `index.js` - JavaScript API exports
- `index.d.ts` - TypeScript type definitions
- `android/` - Android native module
- `ios/` - iOS native module
- `react-native.config.js` - React Native configuration

### When Adding Features

1. Update TypeScript definitions in `index.d.ts`
2. Add native implementations for both platforms
3. Update `index.js` to expose new methods
4. Add error handling and logging
5. Update README if user-facing changes

### TurboModule Migration Learnings

**Full C++/JSI TurboModule Implementation** (v1.4.0+):

**Codegen integration**:

- React Native codegen automatically generates spec implementation (no manual NativeLiveAudioStreamSpec.cpp needed)
- Generated files appear in `android/build/generated/source/codegen/jni/`
- Use `react_codegen_${MODULE_NAME}` library naming pattern (codegen expectation)
- Include generated files via `file(GLOB LIB_CODEGEN_SRCS CONFIGURE_DEPENDS ...)`
- Don't call `target_compile_reactnative_options()` - causes "hermestooling" STL conflict
- Link to `ReactAndroid::reactnative`, `ReactAndroid::jsi`, `fbjni::fbjni` prefab libraries
- Prefab handles library loading - remove `System.loadLibrary()` from Kotlin companion object

**Critical: TypeScript Spec Must Define Methods**: Empty `interface Spec extends TurboModule {}` generates empty Java spec. Kotlin module cannot override methods that don't exist in generated spec. Define all methods in `NativeModule.ts` before codegen.

**Kotlin Module NAME Constant**: Must match TurboModule registry name exactly: `const val NAME = "RNLiveAudioStreamSpec"` not "RNLiveAudioStream" or build fails with "Module not found".

**Generated spec methods must match exactly**: 

Kotlin module extending `NativeLiveAudioStreamSpec` requires exact method signatures from generated Java spec. Small differences cause compilation failures:

- `removeListener(String eventName)` vs `removeListeners(Double count)` - name AND parameter type must match
- `init(ReadableMap)` vs `init(ReadableMap, Promise promise)` - missing Promise param breaks spec compliance
- Promise methods MUST call `resolve()` or `reject()` - methods returning void won't compile

**Regenerating Codegen After Spec Changes**:

```bash
# 1. Delete old codegen
rm -rf android/build/generated android/.cxx

# 2. Regenerate
./gradlew :fugood_react-native-audio-pcm-stream:generateCodegenSchemaFromJavaScript
./gradlew :fugood_react-native-audio-pcm-stream:generateCodegenArtifactsFromSchema

# 3. Sync to node_modules (if linked locally)
cp android/build/generated/source/codegen/java/com/fugood/rnaudiopcm/NativeLiveAudioStreamSpec.java \
   ../deaf-listener/node_modules/@fugood/react-native-audio-pcm-stream/android/build/generated/...
```

**TurboModule vs Legacy Bridge Pattern**:
- Legacy: Kotlin extends `ReactContextBaseJavaModule`, defines methods with `@ReactMethod`
- TurboModule: TypeScript spec → codegen generates abstract spec → Kotlin extends generated spec
- TurboModule requires exact signature match; legacy is more flexible

**React Native 0.81.5 package structure changes**:

- `DeviceEventManagerModule` import path: `com.facebook.react.modules.core.DeviceEventManagerModule` (not legacy location)
- Event emitter access: Use `getReactApplicationContext().getJSModule(DeviceEventManagerModule.RCTDeviceEventEmitter::class.java)`

**Expo autolinking expects specific codegen artifact location**:

- Expected: `android/build/generated/source/codegen/jni/`
- Manual codegen creates: `android/src/main/jni/codegen/`
- Manual codegen outputs: `android/generated/android/app/build/generated/source/codegen/jni/` (wrong)
- Autolinking fails if artifacts aren't in expected location

**build.gradle for TurboModule requires specific structure**:

- Must check `isNewArchitectureEnabled()` before applying plugins
- Apply `'com.facebook.react'` plugin BEFORE `'com.android.library'` plugin (inside check)
- Must declare explicit `namespace` in `android {}` block (consumer apps don't default it)
- Must include `externalNativeBuild { cmake { path = '...' } }`
- Must include `buildFeatures { prefab true }`

**CMakeLists.txt cleanup critical when removing files**:

- Removing `jni_bridge.cpp` doesn't automatically update CMakeLists.txt references
- Build will fail until CMakeLists.txt matches actual files
- All native build files referenced in CMakeLists.txt must exist

**CodegenConfig in package.json triggers generation regardless of spec file presence**:

- Removing `NativeLiveAudioStream.ts` doesn't stop codegen from running
- Codegen runs due to `codegenConfig` in package.json, not spec file existence
- Must remove `codegenConfig` to disable automatic codegen

**React Native internal codegen errors can block all builds**:

- Codegen error in `NativeDOM.js` (React Native internal file) caused build failures
- This error is not related to our library at all
- Codegen errors cascade across all libraries even if our code is correct
- May be React Native 0.81.5 bug or incompatibility

**Multiple codegen artifact locations exist**:

- `android/build/generated/source/codegen/jni/` - What Expo expects (correct)
- `android/generated/android/app/build/generated/source/codegen/jni/` - Manual output (wrong nested structure)
- `android/src/main/jni/codegen/` - Another manual location
- Using wrong location causes autolinking to fail

**Manual codegen path output differs from expectation**:

- Command: `npx react-native codegen --outputPath ./android/generated`
- Actual output: `./android/generated/android/app/build/generated/source/codegen/`
- Extra `android/app/` nesting causes autolinking to not find artifacts

**Workaround for codegen issues**:

- Remove `codegenConfig` from package.json to disable automatic generation
- Use manual codegen artifacts if available
- Or skip C++/JSI implementation and use Kotlin-only module temporarily
