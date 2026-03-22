package com.imxiqi.rnliveaudiostream;

import android.Manifest;
import android.content.pm.PackageManager;
import android.media.AudioFormat;
import android.media.AudioRecord;
import android.media.MediaRecorder.AudioSource;
import android.util.Base64;
import android.util.Log;

import androidx.core.app.ActivityCompat;
import androidx.core.content.ContextCompat;

import com.facebook.react.bridge.Promise;
import com.facebook.react.bridge.ReactApplicationContext;
import com.facebook.react.bridge.ReactContextBaseJavaModule;
import com.facebook.react.bridge.ReactMethod;
import com.facebook.react.bridge.ReadableMap;
import com.facebook.react.modules.core.DeviceEventManagerModule;

import java.lang.Math;

public class RNLiveAudioStreamModule extends ReactContextBaseJavaModule {

    private final ReactApplicationContext reactContext;
    private DeviceEventManagerModule.RCTDeviceEventEmitter eventEmitter;

    private int sampleRateInHz;
    private int channelConfig;
    private int audioFormat;
    private int audioSource;

    private AudioRecord recorder = null;
    private int bufferSize;
    private boolean isRecording;
    private Thread recordingThread = null;
    private final Object lock = new Object();

    private int eventBatchInterval = 50;
    private int currentBatchInterval = 20;
    private final int minBatchInterval = 10;
    private final int maxBatchInterval = 100;
    private long lastEmitTime = 0;
    private StringBuilder batchBuffer = null;

    private static final int PERMISSION_REQUEST_CODE = 1001;

    public RNLiveAudioStreamModule(ReactApplicationContext reactContext) {
        super(reactContext);
        this.reactContext = reactContext;
    }

    @Override
    public String getName() {
        return "RNLiveAudioStream";
    }

    @ReactMethod
    public void checkPermission(Promise promise) {
        int result = ContextCompat.checkSelfPermission(reactContext, Manifest.permission.RECORD_AUDIO);
        promise.resolve(result == PackageManager.PERMISSION_GRANTED);
    }

    @ReactMethod
    public void init(ReadableMap options, Promise promise) {
        sampleRateInHz = 44100;
        if (options.hasKey("sampleRate")) {
            sampleRateInHz = options.getInt("sampleRate");
        }

        channelConfig = AudioFormat.CHANNEL_IN_MONO;
        if (options.hasKey("channels")) {
            if (options.getInt("channels") == 2) {
                channelConfig = AudioFormat.CHANNEL_IN_STEREO;
            }
        }

        audioFormat = AudioFormat.ENCODING_PCM_16BIT;
        if (options.hasKey("bitsPerSample")) {
            if (options.getInt("bitsPerSample") == 8) {
                audioFormat = AudioFormat.ENCODING_PCM_8BIT;
            }
        }

        audioSource = AudioSource.VOICE_RECOGNITION;
        if (options.hasKey("audioSource")) {
            audioSource = options.getInt("audioSource");
        }

        eventBatchInterval = 50;
        if (options.hasKey("eventBatchInterval")) {
            eventBatchInterval = options.getInt("eventBatchInterval");
            if (eventBatchInterval == 0) {
                eventBatchInterval = 0;
            }
        }

        currentBatchInterval = eventBatchInterval == 0 ? 0 : minBatchInterval;
        batchBuffer = null;

        isRecording = false;
        eventEmitter = reactContext.getJSModule(DeviceEventManagerModule.RCTDeviceEventEmitter.class);

        bufferSize = AudioRecord.getMinBufferSize(sampleRateInHz, channelConfig, audioFormat);

        if (options.hasKey("bufferSize")) {
            bufferSize = Math.max(bufferSize, options.getInt("bufferSize"));
        }

        int recordingBufferSize = bufferSize * 3;

        // Try multiple audio sources in order of preference
        int[] fallbackSources = {
            audioSource,                          // User-specified or VOICE_RECOGNITION
            AudioSource.MIC,                     // 1 - basic microphone
            AudioSource.DEFAULT,                  // 0 - system default
            AudioSource.CAMCORDER                // 5 - camcorder (often works)
        };

        // Remove duplicates
        java.util.Arrays.sort(fallbackSources);
        fallbackSources = java.util.Arrays.copyOfRange(fallbackSources, 1, fallbackSources.length);

        recorder = null;

        for (int source : fallbackSources) {
            try {
                Log.d("RNLiveAudioStream", "Trying audio source: " + source + " (VOICE_RECOGNITION=" + AudioSource.VOICE_RECOGNITION + ", MIC=" + AudioSource.MIC + ")");

                AudioRecord testRecorder = new AudioRecord(source, sampleRateInHz, channelConfig, audioFormat, recordingBufferSize);

                if (testRecorder != null && testRecorder.getState() == AudioRecord.STATE_INITIALIZED) {
                    recorder = testRecorder;
                    audioSource = source;
                    Log.i("RNLiveAudioStream", "Successfully initialized with audio source: " + source);
                    promise.resolve(null);
                    return;
                } else {
                    if (testRecorder != null) {
                        testRecorder.release();
                    }
                    Log.w("RNLiveAudioStream", "Audio source " + source + " failed to initialize");
                }
            } catch (IllegalArgumentException e) {
                Log.e("RNLiveAudioStream", "Invalid audio parameters for source " + source + ": " + e.getMessage(), e);
                if (testRecorder != null) {
                    testRecorder.release();
                }
            } catch (SecurityException e) {
                Log.e("RNLiveAudioStream", "Permission denied for audio recording: " + e.getMessage(), e);
                promise.reject("PERMISSION_DENIED", "RECORD_AUDIO permission not granted", e);
                recorder = null;
                return;
            } catch (Exception e) {
                Log.w("RNLiveAudioStream", "Audio source " + source + " threw exception: " + e.getMessage());
            }
        }

        // All sources failed
        String errorMsg = "AudioRecord initialization failed. Check RECORD_AUDIO permission and device capabilities. ";
        errorMsg += "Tried sources: ";
        for (int s : fallbackSources) {
            errorMsg += s + ", ";
        }
        errorMsg += "sampleRate=" + sampleRateInHz + ", channels=" + channelConfig + ", format=" + audioFormat;

        Log.e("RNLiveAudioStream", errorMsg);
        promise.reject("AudioRecord initialization failed", errorMsg);
        recorder = null;
    }

    @ReactMethod
    public void start(Promise promise) {
        synchronized (lock) {
            if (recorder == null) {
                promise.reject("NOT_INITIALIZED", "AudioRecord not initialized. Call init() first.");
                return;
            }
            if (isRecording) {
                promise.reject("ALREADY_RECORDING", "Already recording");
                return;
            }

            isRecording = true;

            try {
                recorder.startRecording();
            } catch (Exception e) {
                Log.e("RNLiveAudioStream", "Failed to start recording: " + e.getMessage());
                isRecording = false;
                promise.reject("START_FAILED", "Failed to start recording: " + e.getMessage(), e);
                return;
            }

            recordingThread = new Thread(new Runnable() {
                public void run() {
                    try {
                        int bytesRead;
                        int count = 0;
                        String base64Data;
                        byte[] buffer = new byte[bufferSize];
                        long emitStartTime;

                        while (isRecording) {
                            bytesRead = recorder.read(buffer, 0, buffer.length);

                            // skip first 2 buffers to eliminate "click sound"
                            if (bytesRead > 0 && ++count > 2) {
                                if (eventBatchInterval == 0) {
                                    // No batching - emit immediately
                                    base64Data = Base64.encodeToString(buffer, 0, bytesRead, Base64.NO_WRAP);
                                    eventEmitter.emit("data", base64Data);
                                } else {
                                    // Collect in batch buffer
                                    if (batchBuffer == null) {
                                        batchBuffer = new StringBuilder();
                                    }
                                    batchBuffer.append(Base64.encodeToString(buffer, 0, bytesRead, Base64.NO_WRAP));

                                    // Check if batch interval reached
                                    long currentTime = System.currentTimeMillis();
                                    if (lastEmitTime == 0) {
                                        lastEmitTime = currentTime;
                                    }

                                    long elapsedSinceLastEmit = currentTime - lastEmitTime;

                                    if (elapsedSinceLastEmit >= currentBatchInterval) {
                                        long emitStartTime = currentTime;
                                        String batch = batchBuffer.toString();
                                        if (!batch.isEmpty()) {
                                            eventEmitter.emit("data", batch);
                                        }
                                        batchBuffer.setLength(0);
                                        lastEmitTime = currentTime;

                                        // Adaptive: Measure emit duration and adjust
                                        long emitDuration = System.currentTimeMillis() - emitStartTime;

                                        // If emit was very fast, increase batch size (decrease frequency)
                                        // If emit was slow, decrease batch size (increase frequency)
                                        if (emitDuration < currentBatchInterval / 3) {
                                            // Very fast JS thread - increase interval
                                            currentBatchInterval = Math.min(currentBatchInterval * 2, maxBatchInterval);
                                        } else if (emitDuration > currentBatchInterval * 2) {
                                            // Slow JS thread - decrease interval
                                            currentBatchInterval = Math.max(currentBatchInterval / 2, minBatchInterval);
                                        }

                                        Log.d("RNLiveAudioStream", "Adaptive batching: emitDuration=" + emitDuration + "ms, newInterval=" + currentBatchInterval + "ms");
                                    }
                                }
                            }
                        }
                        recorder.stop();
                    } catch (Exception e) {
                        Log.e("RNLiveAudioStream", "Recording error: " + e.getMessage());
                        e.printStackTrace();
                    } finally {
                        if (recorder != null) {
                            recorder.release();
                            recorder = null;
                        }
                    }
                }
            });

            recordingThread.start();
            promise.resolve(null);
        }
    }

    @ReactMethod
    public void stop(Promise promise) {
        synchronized (lock) {
            if (!isRecording) {
                promise.reject("NOT_RECORDING", "Not currently recording");
                return;
            }

            isRecording = false;

            // Flush any remaining batch data
            if (batchBuffer != null && batchBuffer.length() > 0) {
                String batch = batchBuffer.toString();
                eventEmitter.emit("data", batch);
                batchBuffer.setLength(0);
            }

            if (recordingThread != null) {
                try {
                    recordingThread.join(1000);
                } catch (InterruptedException e) {
                    Log.e("RNLiveAudioStream", "Thread interrupted during stop: " + e.getMessage());
                    Thread.currentThread().interrupt();
                }
                recordingThread = null;
            }

            promise.resolve(null);
        }
    }

    @Override
    public void onCatalystInstanceDestroy() {
        stop();
        if (recorder != null) {
            recorder.release();
            recorder = null;
        }
        super.onCatalystInstanceDestroy();
    }
}
