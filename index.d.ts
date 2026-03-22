declare module "react-native-live-audio-stream" {
  export interface IAudioRecord {
    init: (options: Options) => Promise<void>
    start: () => Promise<void>
    stop: () => Promise<void>
    checkPermission: () => Promise<boolean>
    on: (event: "data", callback: (data: string) => void) => { remove: () => void }
  }

  export interface AudioError {
    code: string
    message: string
  }

  export interface Options {
    sampleRate?: number
    /**
     * - `1 | 2`
     */
    channels?: 1 | 2
    /**
     * - `8 | 16`
     */
    bitsPerSample?: 8 | 16
    /**
     * Audio source (Android MediaRecorder.AudioSource)
     * - `6` = VOICE_RECOGNITION (default)
     * - `1` = MIC
     * - `0` = DEFAULT
     * - `5` = CAMCORDER
     */
    audioSource?: number
    bufferSize?: number
    /**
     * Event batching interval in milliseconds
     * - `0` = disable batching (emit immediately)
     * - `10-100` = adaptive batching interval (default: 50ms)
     * Adaptive batching adjusts based on JS thread performance
     */
    eventBatchInterval?: 0 | number
  }

  const AudioRecord: IAudioRecord

  export default AudioRecord;
}

  export interface Options {
    sampleRate?: number;
    /**
     * - `1 | 2`
     */
    channels?: number;
    /**
     * - `8 | 16`
     */
    bitsPerSample?: number;
    /**
     * Audio source (Android MediaRecorder.AudioSource)
     * - `6` = VOICE_RECOGNITION (default)
     * - `1` = MIC
     * - `0` = DEFAULT
     * - `5` = CAMCORDER
     */
    audioSource?: number;
    bufferSize?: number;
    /**
     * Event batching interval in milliseconds
     * - `0` = disable batching (emit immediately)
     * - `10-100` = adaptive batching interval (default: 50ms)
     * Adaptive batching adjusts based on JS thread performance
     */
    eventBatchInterval?: number;
  }

  const AudioRecord: IAudioRecord;

  export default AudioRecord;
}
