#import <AVFoundation/AVFoundation.h>
#import <React/RCTEventEmitter.h>
#import <React/RCTLog.h>

#define kNumberBuffers 3

 typedef struct {
    __weak id                 mSelf;
    AudioStreamBasicDescription mDataFormat;
    AudioQueueRef               mQueue;
    AudioQueueBufferRef         mBuffers[kNumberBuffers];
    UInt32                      bufferByteSize;
    SInt64                      mCurrentPacket;
    bool                        mIsRunning;
    int                          mEventBatchInterval;
    int                          mCurrentBatchInterval;
    int                          mMinBatchInterval;
    int                          mMaxBatchInterval;
    CFTimeInterval               mLastEmitTime;
    CFMutableStringRef          mBatchBuffer;
} AQRecordState;

@interface RNLiveAudioStream: RCTEventEmitter <RCTBridgeModule>
    @property (nonatomic, assign) AQRecordState recordState;
@end
