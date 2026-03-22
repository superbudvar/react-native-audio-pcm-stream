# React Native Audio PCM Stream - Improvement Plan

## Project Context

This is a general-purpose React Native native module for streaming live audio PCM data. Target use cases include:

- Voice recognition/transcribing
- Noise monitoring (e.g., airport announcements)
- Real-time audio analysis
- Audio streaming applications

## Improvement Phases

### Phase 1: Critical Fixes (Required for Production)

#### 1.1 Fix Thread Leaks - Android

**File**: `android/src/main/java/com/imxiqi/rnliveaudiostream/RNLiveAudioStreamModule.java`

**Problem**: `stop()` sets flag but doesn't wait for recording thread to finish, causing thread leaks.

**Solution**:

- Add thread reference field
- Implement proper thread cleanup with `join()` and timeout
- Ensure thread is nulled after cleanup

#### 1.2 Fix Memory Leaks - iOS

**File**: `ios/RNLiveAudioStream.h`, `ios/RNLiveAudioStream.m`

**Problem**: Using `__unsafe_unretained` in C callback creates retain cycles preventing deallocation.

**Solution**:

- Change `mSelf` to `__weak` reference
- Add nil checks before `AudioQueueDispose`
- Add null checks for buffer operations

#### 1.3 Add Promise-Based API

**Files**: Both platforms

**Problem**: `init()`, `start()`, `stop()` return void with no error reporting.

**Solution**:

- Add Promise parameters to all async methods
- Implement proper error handling with reject/resolve
- Document error codes

#### 1.4 Add Thread Synchronization

**Files**: Both platforms

**Problem**: Multiple calls to start/stop can cause race conditions.

**Solution**:

- Add synchronization locks
- Validate state before operations
- Prevent concurrent start/stop calls

#### 1.5 Fix Podspec Path

**File**: `RNAudioPcmStream.podspec`

**Problem**: References `'iOS/*.{h,m}'` but directory is lowercase `ios/`.

**Solution**:

- Change to `'ios/*.{h,m}'`
- Test on both platforms

#### 1.6 Remove Duplicate Permission Methods

**File**: `android/src/main/java/com/imxiqi/rnliveaudiostream/RNLiveAudioStreamModule.java`

**Problem**: `checkPermission()` and `hasPermission()` are identical.

**Solution**:

- Remove duplicate method
- Document why only one is needed

### Phase 2: High Priority (Reliability & Performance)

#### 2.1 Implement Adaptive Event Batching

**Files**: Both platforms

**Problem**: Currently emits ~215 events/second at 44.1kHz, overwhelming React Native bridge.

**Solution - Adaptive Batching Algorithm**:

- Start with 20ms batch interval (50 events/sec)
- Monitor JS thread queue depth
- Dynamically adjust between 10-100ms based on load:
  - Low load → decrease interval (10-20ms)
  - High load → increase interval (50-100ms)
- Add configuration option `eventBatchInterval` for manual override (0 = disable batching)
- Start at 10ms (100 events/sec) for low latency

**Benefits**:

- Reduces bridge overhead 4-20x
- Maintains low latency (10-50ms)
- Adapts to device performance
- User-configurable for specific use cases

#### 2.2 Add Module Lifecycle Management

**File**: `android/src/main/java/com/imxiqi/rnliveaudiostream/RNLiveAudioStreamModule.java`

**Problem**: Resources not cleaned up when React instance is destroyed.

**Solution**:

- Implement `onCatalystInstanceDestroy()`
- Stop recording and release resources
- Clean up thread references

#### 2.3 Move Base64 Encoding to Background Thread

**Files**: Both platforms

**Problem**: CPU-intensive Base64 encoding blocks real-time audio thread.

**Solution**:

- Dispatch encoding to background thread
- Emit events from main/UI thread
- Use proper queue management

#### 2.4 Add Comprehensive Error Handling

**Files**: Both platforms

**Problem**: Many AudioQueue/AudioRecord operations lack error checking.

**Solution**:

- Add error checking for all Audio operations
- Emit error events to JavaScript
- Use proper log levels (Log.e/RCTLogError)
- Catch specific exceptions

#### 2.5 Flush Batch Buffer on Stop

**Files**: Both platforms

**Problem**: Remaining batch data not sent when stopping.

**Solution**:

- Flush batch buffer in `stop()` method
- Ensures all data is sent before stopping

### Phase 3: Medium Priority (Best Practices)

#### 3.1 Improve Type Safety

**File**: `index.d.ts`

**Problem**: Options interface too permissive, no error types.

**Solution**:

- Add union types for `audioSource`
- Define error interface with codes
- Add proper JSDoc comments

#### 3.2 Better Exception Handling

**File**: `android/src/main/java/com/imxiqi/rnliveaudiostream/RNLiveAudioStreamModule.java`

**Problem**: Catching generic `Exception` loses context.

**Solution**:

- Catch specific exceptions (IllegalArgument, Security, etc.)
- Log full stack traces
- Handle each exception type appropriately

#### 3.3 Update Documentation

**Files**: `README.md`, `package.json`

**Problem**: Outdated package name references and missing details.

**Solution**:

- Update to correct package name `@fugood/react-native-audio-pcm-stream`
- Document new Promise-based API
- Add error codes reference section
- Add configuration examples
- Document batching behavior

#### 3.4 Update Dependencies

**File**: `package.json`

**Problem**: ESLint 4.19.1, Prettier 1.12.0 are very old.

**Solution**:

- Update ESLint to latest (8.x+)
- Update Prettier to latest (3.x+)
- Add testing dependencies

### Phase 4: Future Enhancements

#### 4.1 Migrate to TurboModules (New Architecture) 🔄 IN PROGRESS

**Progress**: Core implementation complete, testing pending

**Files**: Both platforms

**Problem**: Legacy modules using `ReactContextBaseJavaModule` and `RCTEventEmitter` lack type safety and performance.

**Solution - Complete TurboModules Migration**:

##### 4.1.1 Generate TypeScript Specs ✅ COMPLETED

**Files Created**:

- `NativeLiveAudioStream.ts` - TypeScript spec with TurboModule interface
- Updated `package.json` with codegenConfig pointing to root directory

**Status**: Spec file created and configured, awaiting codegen for platform-specific generated files

##### 4.1.2 Implement NativeModuleSpec in Swift (iOS) ✅ COMPLETED

**Files Created**:

- `ios/RNLiveAudioStream.swift` - Full Swift implementation with Codegen integration
- Updated `RNAudioPcmStream.podspec` to include Swift sources and set Swift 5.0

**Implementation Completed**:

- ✅ Extended `NSObject` and implemented `NativeLiveAudioStreamSpec` interface
- ✅ All methods annotated with `@objc` and proper Promise handling
- ✅ `DispatchQueue` for async operations on background thread
- ✅ Proper error handling with Promise rejection
- ✅ Weak references to prevent retain cycles
- ✅ Base64 encoding on background `DispatchQueue.global().async`
- ✅ Batch buffer management with adaptive algorithm
- ✅ Proper lifecycle management in `deinit`

##### 4.1.3 Implement NativeModuleSpec in Kotlin (Android) ✅ COMPLETED

**Files Created**:

- `android/src/main/java/com/imxiqi/rnliveaudiostream/RNLiveAudioStreamModule.kt` - Full Kotlin implementation
- `android/src/main/java/com/imxiqi/rnliveaudiostream/RNLiveAudioStreamPackage.kt` - Kotlin module factory
- Updated `android/build.gradle` with Kotlin plugin and dependencies

**Implementation Completed**:

- ✅ Extended `NativeLiveAudioStreamSpec` with proper Promise handling
- ✅ All methods properly implemented with type safety
- ✅ Background thread for encoding and event emission
- ✅ Proper error handling with Promise rejection
- ✅ Thread synchronization with `synchronized(lock)` blocks
- ✅ Adaptive batching algorithm from Java implementation
- ✅ Base64 encoding in background thread
- ✅ Batch buffer management
- ✅ Proper lifecycle cleanup in `onCatalystInstanceDestroy()`

##### 4.1.4 Update Package Configuration ✅ COMPLETED

**Changes Completed**:

- ✅ Updated `package.json` with codegenConfig pointing to root directory
- ✅ Updated `RNAudioPcmStream.podspec` to include Swift files and set Swift 5.0
- ✅ Updated `android/build.gradle` with Kotlin plugin and stdlib dependency
- ✅ Both iOS and Android configurations ready for TurboModules

**Current Configuration**:

```json
{
  "codegenConfig": {
    "name": "RNLiveAudioStreamSpec",
    "type": "modules",
    "jsSrcsDir": "."
  }
}
```

**Podspec changes**:

```ruby
s.source_files = 'ios/*.{h,m,swift}'
s.swift_version = '5.0'
```

**Gradle changes**:

```gradle
apply plugin: 'kotlin-android'

dependencies {
    implementation "org.jetbrains.kotlin:kotlin-stdlib:${safeExtGet('kotlinVersion', '1.8.0')}"
}
```

##### 4.1.5 Create Migration Guide ✅ COMPLETED

**File Created**: `MIGRATION.md` in project root

**Content Included**:

- ✅ API changes (Promise-based from v1.3.0, hasPermission removed)
- ✅ Native module file changes (.java → .kt, .m → .swift)
- ✅ New Architecture opt-in via React Native config
- ✅ Testing steps for both architectures
- ✅ Performance differences
- ✅ Common migration issues and solutions
- ✅ Error codes reference table
- ✅ Rollback plan
- ✅ Testing checklist

##### 4.1.6 Testing & Validation 🔄 READY FOR TESTING

**Implementation Status**: ✅ COMPLETE

All code generation and implementation is complete:

- ✅ TypeScript spec (`NativeLiveAudioStream.ts`)
- ✅ Swift TurboModule (`ios/RNLiveAudioStream.swift`)
- ✅ Kotlin TurboModule (`android/.../RNLiveAudioStreamModule.kt`)
- ✅ Generated specs (iOS: `RNLiveAudioStreamSpec.h`, Android: `NativeLiveAudioStreamSpec.java`)
- ✅ Podspec and Gradle configuration updated
- ✅ .gitignore updated to exclude build outputs

**Test scenarios** (requires app integration):

- [ ] Basic functionality (init/start/stop/permissions)
- [ ] Adaptive batching behavior (different intervals)
- [ ] Error handling (invalid params, permission denied)
- [ ] Memory leaks (start/stop repeatedly)
- [ ] Performance (bridge overhead with/without batching)

**Validation**:

- ✅ Codegen runs successfully
- ✅ Generated specs created in correct locations
- ✅ TypeScript definitions compile correctly
- [ ] Build with Old and New Architecture
- [ ] Performance benchmarking before/after migration
- [ ] Test on real devices (iOS and Android)

#### 4.2 Add Automated Tests

**Test structure**:

```
__tests__/
├── jest/
│   ├── api.test.ts
│   └── batching.test.ts
├── android/src/test/
│   ├── AudioRecordTest.kt
│   ├── BatchingTest.kt
│   └── ModuleTest.kt
└── ios/
    └── RNLiveAudioStreamTests/
        ├── AudioRecordTests.m
        ├── BatchingTests.m
        └── ModuleTests.m
```

**Coverage goals**:

- JavaScript API: 90%+
- Android module: 70%+
- iOS module: 70%+
- Integration tests

#### 4.3 Add Performance Monitoring

**Implementation**:

- Track buffer processing times (encode duration, batch emit duration)
- Track event emission rate (events/second)
- Expose metrics via debug API
- Log warnings for performance degradation

#### 4.4 Support Web Platform

**Implementation**:

- Use Web Audio API
- Map AudioRecord/AudioQueue behavior to Web Audio
- Handle browser permissions
- Support WebRTC-like use cases

## Implementation Order

1. **Phase 1 fixes first** - these are critical bugs that prevent production use ✅ **COMPLETED**
2. **Phase 2 next** - these improve reliability and add adaptive batching ✅ **COMPLETED**
3. **Phase 3 for polish** - better types, documentation, and dev experience ✅ **COMPLETED**
4. **Phase 4 last** - major features that can be deferred 🔄 **IN PROGRESS**

## Testing Strategy

After each phase:

1. Run manual tests on Android device
2. Run manual tests on iOS device
3. Test error scenarios (permission denied, invalid params)
4. Test memory leaks (start/stop repeatedly)
5. Test performance with long recordings (10+ minutes)

## Notes for Library Users

### Adaptive Batching Behavior (v1.3.0)

The adaptive batching algorithm will:

- Start with 20ms interval (50 events/sec)
- Monitor JavaScript thread performance
- Automatically adjust between 10-100ms based on load
- Be transparent to users in most cases

For specific use cases requiring ultra-low latency:

```typescript
const options = {
  eventBatchInterval: 0, // Disable batching
};
```

For maximum performance with acceptable latency:

```typescript
const options = {
  eventBatchInterval: 100, // 100ms batches
};
```

### Breaking Changes

**v1.3.0 (Current release):**

- API is now Promise-based (init, start, stop return Promise<void>)
- Removed hasPermission() method
- Adaptive batching enabled by default (50ms)

**v2.0.0 (After Phase 4 - TurboModules):**

- Native module files migrated to Kotlin/Swift
- New Architecture opt-in available
- Breaking changes documented in MIGRATION.md
- Full TypeScript type safety with generated specs
