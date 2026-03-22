declare module "react-native-live-audio-stream" {
  export interface IAudioRecord {
    init: (options: Options) => Promise<void>;
    start: () => Promise<void>;
    stop: () => Promise<void>;
    checkPermission: () => Promise<boolean>;
    on: (
      event: "data",
      callback: (data: string) => void,
    ) => { remove: () => void };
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
  }

  const AudioRecord: IAudioRecord;

  export default AudioRecord;
}
