#import "RNLiveAudioStream.h"

@implementation RNLiveAudioStream

RCT_EXPORT_MODULE();

RCT_EXPORT_METHOD(init:(NSDictionary *) options
                  resolver:(RCTPromiseResolveBlock)resolve
                  rejecter:(RCTPromiseRejectBlock)reject) {
    RCTLogInfo(@"[RNLiveAudioStream] init");
    @try {
        _recordState.mDataFormat.mSampleRate        = options[@"sampleRate"] == nil ? 44100 : [options[@"sampleRate"] doubleValue];
        _recordState.mDataFormat.mBitsPerChannel    = options[@"bitsPerSample"] == nil ? 16 : [options[@"bitsPerSample"] unsignedIntValue];
        _recordState.mDataFormat.mChannelsPerFrame  = options[@"channels"] == nil ? 1 : [options[@"channels"] unsignedIntValue];
        _recordState.mDataFormat.mBytesPerPacket    = (_recordState.mDataFormat.mBitsPerChannel / 8) * _recordState.mDataFormat.mChannelsPerFrame;
        _recordState.mDataFormat.mBytesPerFrame     = _recordState.mDataFormat.mBytesPerPacket;
        _recordState.mDataFormat.mFramesPerPacket   = 1;
        _recordState.mDataFormat.mReserved          = 0;
        _recordState.mDataFormat.mFormatID          = kAudioFormatLinearPCM;
        _recordState.mDataFormat.mFormatFlags       = _recordState.mDataFormat.mBitsPerChannel == 8 ? kLinearPCMFormatFlagIsPacked : (kLinearPCMFormatFlagIsSignedInteger | kLinearPCMFormatFlagIsPacked);
        _recordState.bufferByteSize                 = options[@"bufferSize"] == nil ? 2048 : [options[@"bufferSize"] unsignedIntValue];
        _recordState.mSelf = self;
        resolve(nil);
    } @catch (NSException *exception) {
        RCTLogError(@"[RNLiveAudioStream] Init failed: %@", exception.reason);
        reject(@"INIT_FAILED", exception.reason, nil);
    }
}

RCT_EXPORT_METHOD(start:(RCTPromiseResolveBlock)resolve
                  rejecter:(RCTPromiseRejectBlock)reject) {
    RCTLogInfo(@"[RNLiveAudioStream] start");
    
    if (_recordState.mIsRunning) {
        reject(@"ALREADY_RECORDING", @"Already recording", nil);
        return;
    }

    AVAudioSession *audioSession = [AVAudioSession sharedInstance];
    NSError *error = nil;
    BOOL success;

    // Apple recommended:
    // Instead of setting your category and mode properties independently, set them at the same time
    if (@available(iOS 10.0, *)) {
        success = [audioSession setCategory: AVAudioSessionCategoryPlayAndRecord
                                        mode: AVAudioSessionModeDefault
                                     options: AVAudioSessionCategoryOptionDefaultToSpeaker |
                                              AVAudioSessionCategoryOptionAllowBluetooth |
                                              AVAudioSessionCategoryOptionAllowAirPlay
                                       error: &error];
    } else {
        success = [audioSession setCategory: AVAudioSessionCategoryPlayAndRecord withOptions: AVAudioSessionCategoryOptionDefaultToSpeaker error: &error];
        success = [audioSession setMode: AVAudioSessionModeDefault error: &error] && success;
    }
    if (!success || error != nil) {
        RCTLogError(@"[RNLiveAudioStream] Problem setting up AVAudioSession category and mode. Error: %@", error);
        reject(@"AUDIO_SESSION_FAILED", error.localizedDescription, error);
        return;
    }

    _recordState.mIsRunning = true;

    OSStatus status = AudioQueueNewInput(&_recordState.mDataFormat, HandleInputBuffer, &_recordState, NULL, NULL, 0, &_recordState.mQueue);
    if (status != 0) {
        RCTLogError(@"[RNLiveAudioStream] Record Failed. Cannot initialize AudioQueueNewInput. status: %i", (int) status);
        _recordState.mIsRunning = false;
        reject(@"AUDIO_QUEUE_FAILED", [NSString stringWithFormat:@"Failed to initialize AudioQueue: %d", (int)status], nil);
        return;
    }

    for (int i = 0; i < kNumberBuffers; i++) {
        OSStatus bufferStatus = AudioQueueAllocateBuffer(_recordState.mQueue, _recordState.bufferByteSize, &_recordState.mBuffers[i]);
        if (bufferStatus != 0) {
            RCTLogError(@"[RNLiveAudioStream] Failed to allocate buffer %d: %d", i, (int)bufferStatus);
            AudioQueueDispose(_recordState.mQueue, true);
            _recordState.mQueue = NULL;
            _recordState.mIsRunning = false;
            reject(@"BUFFER_ALLOC_FAILED", [NSString stringWithFormat:@"Failed to allocate buffer: %d", (int)bufferStatus], nil);
            return;
        }
        AudioQueueEnqueueBuffer(_recordState.mQueue, _recordState.mBuffers[i], 0, NULL);
    }

    OSStatus startStatus = AudioQueueStart(_recordState.mQueue, NULL);
    if (startStatus != 0) {
        RCTLogError(@"[RNLiveAudioStream] Failed to start AudioQueue: %d", (int)startStatus);
        AudioQueueDispose(_recordState.mQueue, true);
        _recordState.mQueue = NULL;
        _recordState.mIsRunning = false;
        reject(@"AUDIO_QUEUE_START_FAILED", [NSString stringWithFormat:@"Failed to start AudioQueue: %d", (int)startStatus], nil);
        return;
    }

    resolve(nil);
}

RCT_EXPORT_METHOD(stop:(RCTPromiseResolveBlock)resolve
                 rejecter:(RCTPromiseRejectBlock)reject) {
    RCTLogInfo(@"[RNLiveAudioStream] stop");
    
    if (!_recordState.mIsRunning) {
        reject(@"NOT_RECORDING", @"Not currently recording", nil);
        return;
    }

    if (_recordState.mQueue != NULL) {
        _recordState.mIsRunning = false;
        AudioQueueStop(_recordState.mQueue, true);
        for (int i = 0; i < kNumberBuffers; i++) {
            if (_recordState.mBuffers[i] != NULL) {
                AudioQueueFreeBuffer(_recordState.mQueue, _recordState.mBuffers[i]);
                _recordState.mBuffers[i] = NULL;
            }
        }
        AudioQueueDispose(_recordState.mQueue, true);
        _recordState.mQueue = NULL;
    }

    resolve(nil);
}

void HandleInputBuffer(void *inUserData,
                       AudioQueueRef inAQ,
                       AudioQueueBufferRef inBuffer,
                       const AudioTimeStamp *inStartTime,
                       UInt32 inNumPackets,
                       const AudioStreamPacketDescription *inPacketDesc) {
    AQRecordState* pRecordState = (AQRecordState *)inUserData;

    if (!pRecordState->mIsRunning) {
        return;
    }

    short *samples = (short *) inBuffer->mAudioData;
    long nsamples = inBuffer->mAudioDataByteSize;
    NSData *data = [NSData dataWithBytes:samples length:nsamples];
    NSString *str = [data base64EncodedStringWithOptions:0];
    [pRecordState->mSelf sendEventWithName:@"data" body:str];

    AudioQueueEnqueueBuffer(pRecordState->mQueue, inBuffer, 0, NULL);
}

- (NSArray<NSString *> *)supportedEvents {
    return @[@"data"];
}

 - (void)dealloc {
    RCTLogInfo(@"[RNLiveAudioStream] dealloc");
    if (_recordState.mQueue != NULL) {
        AudioQueueStop(_recordState.mQueue, true);
        for (int i = 0; i < kNumberBuffers; i++) {
            if (_recordState.mBuffers[i] != NULL) {
                AudioQueueFreeBuffer(_recordState.mQueue, _recordState.mBuffers[i]);
            }
        }
        AudioQueueDispose(_recordState.mQueue, true);
        _recordState.mQueue = NULL;
    }
}

@end
