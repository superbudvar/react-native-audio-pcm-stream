import Foundation
import AVFoundation
import React

@objc(RNLiveAudioStream)
class RNLiveAudioStream: NativeLiveAudioStreamSpecBase, NativeLiveAudioStreamSpec {

  let kNumberBuffers: Int32 = 3

  struct AQRecordState {
    var mDataFormat = AudioStreamBasicDescription()
    var mQueue: AudioQueueRef?
    var mBuffers: [AudioQueueBufferRef?] = Array(repeating: nil, count: 3)
    var bufferByteSize: UInt32 = 0
    var mIsRunning: Bool = false
    var mEventBatchInterval: Int = 50
    var mCurrentBatchInterval: Int = 10
    var mMinBatchInterval: Int = 10
    var mMaxBatchInterval: Int = 100
    var mLastEmitTime: CFTimeInterval = 0
    var mBatchBuffer: CFMutableString?
  }

  var recordState = AQRecordState()

  @objc
  @objc(getName)
  func getName() -> String {
    return "RNLiveAudioStream"
  }

  @objc(checkPermission:reject:)
  func checkPermission(_ resolve: @escaping RCTPromiseResolveBlock, reject: @escaping RCTPromiseRejectBlock) {
    let status = AVCaptureDevice.authorizationStatus(for: .audio)
    let authorized = status == .authorized
    resolve(authorized)
  }

  @objc(init:resolve:reject:)
  func init(_ options: NSDictionary, resolve: @escaping RCTPromiseResolveBlock, reject: @escaping RCTPromiseRejectBlock) {
    do {
      recordState.mDataFormat.mSampleRate = options["sampleRate"] as? Double ?? 44100
      recordState.mDataFormat.mBitsPerChannel = UInt32(options["bitsPerSample"] as? Int ?? 16)
      recordState.mDataFormat.mChannelsPerFrame = UInt32(options["channels"] as? Int ?? 1)
      recordState.mDataFormat.mBytesPerPacket = (recordState.mDataFormat.mBitsPerChannel / 8) * recordState.mDataFormat.mChannelsPerFrame
      recordState.mDataFormat.mBytesPerFrame = recordState.mDataFormat.mBytesPerPacket
      recordState.mDataFormat.mFramesPerPacket = 1
      recordState.mDataFormat.mReserved = 0
      recordState.mDataFormat.mFormatID = kAudioFormatLinearPCM
      recordState.mDataFormat.mFormatFlags = recordState.mDataFormat.mBitsPerChannel == 8 ?
        kLinearPCMFormatFlagIsPacked :
        (kLinearPCMFormatFlagIsSignedInteger | kLinearPCMFormatFlagIsPacked)
      recordState.bufferByteSize = UInt32(options["bufferSize"] as? Int ?? 2048)

      if let eventBatchInterval = options["eventBatchInterval"] as? Int {
        recordState.mEventBatchInterval = eventBatchInterval
      } else {
        recordState.mEventBatchInterval = 50
      }

      if recordState.mEventBatchInterval == 0 {
        recordState.mCurrentBatchInterval = 0
      } else {
        recordState.mMinBatchInterval = 10
        recordState.mMaxBatchInterval = 100
        recordState.mCurrentBatchInterval = recordState.mMinBatchInterval
      }

      recordState.mLastEmitTime = 0
      recordState.mBatchBuffer = nil

      resolve(nil)
    } catch {
      RCTLogError("[RNLiveAudioStream] Init failed: \(error.localizedDescription)")
      reject("INIT_FAILED", error.localizedDescription, error)
    }
  }

  @objc(start:reject:)
  func start(_ resolve: @escaping RCTPromiseResolveBlock, reject: @escaping RCTPromiseRejectBlock) {
    RCTLogInfo("[RNLiveAudioStream] start")

    if recordState.mIsRunning {
      reject("ALREADY_RECORDING", "Already recording", nil)
      return
    }

    let audioSession = AVAudioSession.sharedInstance()
    var error: NSError?

    do {
      if #available(iOS 10.0, *) {
        try audioSession.setCategory(
          AVAudioSession.Category.playAndRecord,
          mode: AVAudioSession.Mode.default,
          options: [
            AVAudioSession.CategoryOptions.defaultToSpeaker,
            AVAudioSession.CategoryOptions.allowBluetooth,
            AVAudioSession.CategoryOptions.allowAirPlay
          ]
        )
      } else {
        try audioSession.setCategory(AVAudioSession.Category.playAndRecord,
                                      mode: AVAudioSession.Mode.default,
                                      options: [AVAudioSession.CategoryOptions.defaultToSpeaker])
      }
    } catch let err as NSError {
      RCTLogError("[RNLiveAudioStream] Problem setting up AVAudioSession category and mode. Error: \(err)")
      reject("AUDIO_SESSION_FAILED", err.localizedDescription, err)
      return
    }

    recordState.mIsRunning = true

    let queueStatus = AudioQueueNewInput(
      &recordState.mDataFormat,
      handleInputBuffer,
      Unmanaged.passUnretained(self).toOpaque(),
      nil,
      nil,
      0,
      &recordState.mQueue
    )

    if queueStatus != 0 {
      RCTLogError("[RNLiveAudioStream] Record Failed. Cannot initialize AudioQueueNewInput. status: \(queueStatus)")
      recordState.mIsRunning = false
      reject("AUDIO_QUEUE_FAILED", "Failed to initialize AudioQueue: \(queueStatus)", nil)
      return
    }

    for i in 0..<kNumberBuffers {
      let bufferStatus = AudioQueueAllocateBuffer(recordState.mQueue!, recordState.bufferByteSize, &recordState.mBuffers[Int(i)])
      if bufferStatus != 0 {
        RCTLogError("[RNLiveAudioStream] Failed to allocate buffer \(i): \(bufferStatus)")
        AudioQueueDispose(recordState.mQueue!, true)
        recordState.mQueue = nil
        recordState.mIsRunning = false
        reject("BUFFER_ALLOC_FAILED", "Failed to allocate buffer: \(bufferStatus)", nil)
        return
      }
      AudioQueueEnqueueBuffer(recordState.mQueue!, recordState.mBuffers[Int(i)]!, 0, nil)
    }

    let startStatus = AudioQueueStart(recordState.mQueue!, nil)
    if startStatus != 0 {
      RCTLogError("[RNLiveAudioStream] Failed to start AudioQueue: \(startStatus)")
      AudioQueueDispose(recordState.mQueue!, true)
      recordState.mQueue = nil
      recordState.mIsRunning = false
      reject("AUDIO_QUEUE_START_FAILED", "Failed to start AudioQueue: \(startStatus)", nil)
      return
    }

    resolve(nil)
  }

  @objc(stop:reject:)
  func stop(_ resolve: @escaping RCTPromiseResolveBlock, reject: @escaping RCTPromiseRejectBlock) {
    RCTLogInfo("[RNLiveAudioStream] stop")

    if !recordState.mIsRunning {
      reject("NOT_RECORDING", "Not currently recording", nil)
      return
    }

    if let batchBuffer = recordState.mBatchBuffer, CFStringGetLength(batchBuffer) > 0 {
      let batch = batchBuffer as String
      sendEvent(withName: "data", body: batch)
      CFStringDelete(batchBuffer)
      recordState.mBatchBuffer = nil
    }

    if let queue = recordState.mQueue {
      recordState.mIsRunning = false
      AudioQueueStop(queue, true)
      for i in 0..<kNumberBuffers {
        if let buffer = recordState.mBuffers[Int(i)] {
          AudioQueueFreeBuffer(queue, buffer)
          recordState.mBuffers[Int(i)] = nil
        }
      }
      AudioQueueDispose(queue, true)
      recordState.mQueue = nil
    }

    resolve(nil)
  }

  @objc(addListener:)
  func addListener(_ eventType: String!) {
    // Required by EventEmitter protocol
  }

  @objc(removeListeners:)
  func removeListeners(_ count: Double) {
    // Required by EventEmitter protocol
  }

  func supportedEvents() -> [String]! {
    return ["data"]
  }

  func sendEvent(withName name: String, body: Any?) {
    if let bridge = self.bridge {
      bridge.eventDispatcher().sendAppEvent(withName: name, body: body)
    }
  }

  private func handleInputBuffer(
    _ inUserData: UnsafeMutableRawPointer,
    _ inAQ: AudioQueueRef,
    _ inBuffer: AudioQueueBufferRef,
    _ inStartTime: UnsafePointer<AudioTimeStamp>,
    _ inNumPackets: UInt32,
    _ inPacketDesc: UnsafePointer<AudioStreamPacketDescription>?
  ) {
    guard let pRecordState = inUserData.assumingMemoryBound(to: AQRecordState.self).pointee as? AQRecordState else {
      return
    }

    guard pRecordState.mIsRunning else { return }

    let samples = inBuffer.pointee.mAudioData.assumingMemoryBound(to: Int16.self)
    let nsamples = inBuffer.pointee.mAudioDataByteSize

    if pRecordState.mEventBatchInterval == 0 {
      let data = Data(bytes: samples, count: Int(nsamples))
      let str = data.base64EncodedString(options: [])

      DispatchQueue.main.async { [weak self] in
        self?.sendEvent(withName: "data", body: str)
      }
    } else {
      let data = Data(bytes: samples, count: Int(nsamples))
      let str = data.base64EncodedString(options: [])

      if pRecordState.mBatchBuffer == nil {
        pRecordState.mBatchBuffer = CFStringCreateMutableCopy(kCFAllocatorDefault, 0, nil)
      }

      CFStringAppendCString(pRecordState.mBatchBuffer!, str, CFStringEncoding.utf8)

      let currentTime = CFAbsoluteTimeGetCurrent()
      if pRecordState.mLastEmitTime == 0 {
        pRecordState.mLastEmitTime = currentTime
      }

      let elapsedSinceLastEmit = currentTime - pRecordState.mLastEmitTime

      if elapsedSinceLastEmit >= CFTimeInterval(pRecordState.mCurrentBatchInterval) / 1000.0 {
        let emitStartTime = currentTime
        let batch = pRecordState.mBatchBuffer! as String

        if !batch.isEmpty {
          DispatchQueue.main.async { [weak self] in
            self?.sendEvent(withName: "data", body: batch)
          }
        }

        CFStringDelete(pRecordState.mBatchBuffer!, CFRange(location: 0, length: CFStringGetLength(pRecordState.mBatchBuffer!)))
        pRecordState.mLastEmitTime = currentTime

        let emitDuration = currentTime - emitStartTime
        let currentIntervalSec = CFTimeInterval(pRecordState.mCurrentBatchInterval) / 1000.0

        if emitDuration < currentIntervalSec / 3.0 {
          pRecordState.mCurrentBatchInterval = min(pRecordState.mCurrentBatchInterval * 2, pRecordState.mMaxBatchInterval)
        } else if emitDuration > currentIntervalSec * 2.0 {
          pRecordState.mCurrentBatchInterval = max(pRecordState.mCurrentBatchInterval / 2, pRecordState.mMinBatchInterval)
        }
      }
    }

    AudioQueueEnqueueBuffer(pRecordState.mQueue!, inBuffer, 0, nil)
  }

  deinit {
    RCTLogInfo("[RNLiveAudioStream] dealloc")

    if let batchBuffer = recordState.mBatchBuffer {
      CFStringDelete(batchBuffer)
      recordState.mBatchBuffer = nil
    }

    if let queue = recordState.mQueue {
      AudioQueueStop(queue, true)
      for i in 0..<kNumberBuffers {
        if let buffer = recordState.mBuffers[Int(i)] {
          AudioQueueFreeBuffer(queue, buffer)
          recordState.mBuffers[Int(i)] = nil
        }
      }
      AudioQueueDispose(queue, true)
      recordState.mQueue = nil
    }
  }
}

func handleInputBuffer(
  _ inUserData: UnsafeMutableRawPointer,
  _ inAQ: AudioQueueRef,
  _ inBuffer: AudioQueueBufferRef,
  _ inStartTime: UnsafePointer<AudioTimeStamp>,
  _ inNumPackets: UInt32,
  _ inPacketDesc: UnsafePointer<AudioStreamPacketDescription>?
) {
  let audioStream = Unmanaged<RNLiveAudioStream>.fromOpaque(inUserData).takeUnretainedValue()
  audioStream.handleInputBuffer(inUserData, inAQ, inBuffer, inStartTime, inNumPackets, inPacketDesc)
}
