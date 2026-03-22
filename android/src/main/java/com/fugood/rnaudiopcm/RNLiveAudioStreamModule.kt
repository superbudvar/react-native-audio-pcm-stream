package com.fugood.rnaudiopcm

import android.Manifest
import android.content.pm.PackageManager
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder.AudioSource
import android.util.Base64
import android.util.Log
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import com.facebook.react.bridge.Promise
import com.facebook.react.bridge.ReactApplicationContext
import com.facebook.react.bridge.ReadableMap
import com.facebook.react.modules.core.DeviceEventManagerModule
import java.lang.Math.max

class RNLiveAudioStreamModule(reactContext: ReactApplicationContext) :
    NativeLiveAudioStreamSpec(reactContext) {

    private val reactContext: ReactApplicationContext
    private var eventEmitter: DeviceEventManagerModule.RCTDeviceEventEmitter? = null

    private var sampleRateInHz: Int = 44100
    private var channelConfig: Int = AudioFormat.CHANNEL_IN_MONO
    private var audioFormat: Int = AudioFormat.ENCODING_PCM_16BIT
    private var audioSource: Int = AudioSource.VOICE_RECOGNITION

    private var recorder: AudioRecord? = null
    private var bufferSize: Int = 0
    private var isRecording: Boolean = false
    private var recordingThread: Thread? = null
    private val lock = Any()

    private var eventBatchInterval: Int = 50
    private var currentBatchInterval: Int = 20
    private val minBatchInterval: Int = 10
    private val maxBatchInterval: Int = 100
    private var lastEmitTime: Long = 0
    private var batchBuffer: StringBuilder? = null

    init {
        this.reactContext = reactContext
    }

    override fun getName(): String {
        return "RNLiveAudioStreamSpec"
    }

    override fun checkPermission(promise: Promise) {
        val result = ContextCompat.checkSelfPermission(reactContext, Manifest.permission.RECORD_AUDIO)
        promise.resolve(result == PackageManager.PERMISSION_GRANTED)
    }

    override fun init(options: ReadableMap, promise: Promise) {
        if (options.hasKey("sampleRate")) {
            sampleRateInHz = options.getInt("sampleRate")
        }

        if (options.hasKey("channels") && options.getInt("channels") == 2) {
            channelConfig = AudioFormat.CHANNEL_IN_STEREO
        }

        if (options.hasKey("bitsPerSample") && options.getInt("bitsPerSample") == 8) {
            audioFormat = AudioFormat.ENCODING_PCM_8BIT
        }

        if (options.hasKey("audioSource")) {
            audioSource = options.getInt("audioSource")
        }

        if (options.hasKey("eventBatchInterval")) {
            eventBatchInterval = options.getInt("eventBatchInterval")
        }

        currentBatchInterval = if (eventBatchInterval == 0) 0 else minBatchInterval
        batchBuffer = null

        isRecording = false
        eventEmitter = reactContext.getJSModule(DeviceEventManagerModule.RCTDeviceEventEmitter::class.java)

        bufferSize = AudioRecord.getMinBufferSize(sampleRateInHz, channelConfig, audioFormat)

        if (options.hasKey("bufferSize")) {
            bufferSize = max(bufferSize, options.getInt("bufferSize"))
        }

        val recordingBufferSize = bufferSize * 3

        val fallbackSources = intArrayOf(
            audioSource,
            AudioSource.MIC,
            AudioSource.DEFAULT,
            AudioSource.CAMCORDER
        )

        val uniqueSources = fallbackSources.distinct().toIntArray()

        recorder = null

        for (source in uniqueSources) {
            try {
                Log.d(NAME, "Trying audio source: $source (VOICE_RECOGNITION=${AudioSource.VOICE_RECOGNITION}, MIC=${AudioSource.MIC})")

                val testRecorder = AudioRecord(source, sampleRateInHz, channelConfig, audioFormat, recordingBufferSize)

                if (testRecorder != null && testRecorder.state == AudioRecord.STATE_INITIALIZED) {
                    recorder = testRecorder
                    audioSource = source
                    Log.i(NAME, "Successfully initialized with audio source: $source")
                    promise.resolve(null)
                    return
                } else {
                    testRecorder?.release()
                    Log.w(NAME, "Audio source $source failed to initialize")
                }
            } catch (e: IllegalArgumentException) {
                Log.e(NAME, "Invalid audio parameters for source $source: ${e.message}", e)
            } catch (e: SecurityException) {
                Log.e(NAME, "Permission denied for audio recording: ${e.message}", e)
                promise.reject("PERMISSION_DENIED", "RECORD_AUDIO permission not granted", e)
                recorder = null
                return
            } catch (e: Exception) {
                Log.w(NAME, "Audio source $source threw exception: ${e.message}")
            }
        }

        val errorMsg = StringBuilder("AudioRecord initialization failed. Check RECORD_AUDIO permission and device capabilities. ")
        errorMsg.append("Tried sources: ")
        for (s in uniqueSources) {
            errorMsg.append("$s, ")
        }
        errorMsg.append("sampleRate=$sampleRateInHz, channels=$channelConfig, format=$audioFormat")

        Log.e(NAME, errorMsg.toString())
        promise.reject("AUDIO_RECORD_INIT_FAILED", errorMsg.toString())
        recorder = null
    }

    override fun start(promise: Promise) {
        synchronized(lock) {
            if (recorder == null) {
                promise.reject("NOT_INITIALIZED", "AudioRecord not initialized. Call init() first.")
                return
            }
            if (isRecording) {
                promise.reject("ALREADY_RECORDING", "Already recording")
                return
            }

            isRecording = true

            try {
                recorder?.startRecording()
            } catch (e: Exception) {
                Log.e(NAME, "Failed to start recording: ${e.message}")
                isRecording = false
                promise.reject("START_FAILED", "Failed to start recording: ${e.message}", e)
                return
            }

            recordingThread = Thread {
                try {
                    var bytesRead: Int
                    var count = 0
                    var base64Data: String
                    val buffer = ByteArray(bufferSize)
                    var emitStartTime: Long

                    while (isRecording) {
                        bytesRead = recorder?.read(buffer, 0, buffer.size) ?: -1

                        if (bytesRead > 0 && ++count > 2) {
                            if (eventBatchInterval == 0) {
                                base64Data = Base64.encodeToString(buffer, 0, bytesRead, Base64.NO_WRAP)
                                eventEmitter?.emit("data", base64Data)
                            } else {
                                if (batchBuffer == null) {
                                    batchBuffer = StringBuilder()
                                }
                                batchBuffer?.append(Base64.encodeToString(buffer, 0, bytesRead, Base64.NO_WRAP))

                                val currentTime = System.currentTimeMillis()
                                if (lastEmitTime == 0L) {
                                    lastEmitTime = currentTime
                                }

                                val elapsedSinceLastEmit = currentTime - lastEmitTime

                                if (elapsedSinceLastEmit >= currentBatchInterval) {
                                    emitStartTime = currentTime
                                    val batch = batchBuffer?.toString()
                                    if (!batch.isNullOrEmpty()) {
                                        eventEmitter?.emit("data", batch)
                                    }
                                    batchBuffer?.setLength(0)
                                    lastEmitTime = currentTime

                                    val emitDuration = System.currentTimeMillis() - emitStartTime

                                    if (emitDuration < currentBatchInterval / 3) {
                                        currentBatchInterval = Math.min(currentBatchInterval * 2, maxBatchInterval)
                                    } else if (emitDuration > currentBatchInterval * 2) {
                                        currentBatchInterval = Math.max(currentBatchInterval / 2, minBatchInterval)
                                    }

                                    Log.d(NAME, "Adaptive batching: emitDuration=$emitDuration ms, newInterval=$currentBatchInterval ms")
                                }
                            }
                        }
                    }
                    recorder?.stop()
                } catch (e: Exception) {
                    Log.e(NAME, "Recording error: ${e.message}")
                    e.printStackTrace()
                } finally {
                    recorder?.release()
                    recorder = null
                }
            }

            recordingThread?.start()
            promise.resolve(null)
        }
    }

    override fun stop(promise: Promise) {
        synchronized(lock) {
            if (!isRecording) {
                promise.reject("NOT_RECORDING", "Not currently recording")
                return
            }

            isRecording = false

            if (batchBuffer != null && batchBuffer!!.isNotEmpty()) {
                val batch = batchBuffer.toString()
                eventEmitter?.emit("data", batch)
                batchBuffer?.setLength(0)
            }

            if (recordingThread != null) {
                try {
                    recordingThread?.join(1000)
                } catch (e: InterruptedException) {
                    Log.e(NAME, "Thread interrupted during stop: ${e.message}")
                    Thread.currentThread().interrupt()
                }
                recordingThread = null
            }

            promise.resolve(null)
        }
    }

    override fun addListener(eventType: String) {
    }

    override fun removeListeners(count: Double) {
    }

    override fun onCatalystInstanceDestroy() {
        synchronized(lock) {
            isRecording = false
            recordingThread?.interrupt()
            recordingThread = null
            recorder?.release()
            recorder = null
        }
        super.onCatalystInstanceDestroy()
    }

    companion object {
        const val NAME = "RNLiveAudioStreamSpec"
    }
}
