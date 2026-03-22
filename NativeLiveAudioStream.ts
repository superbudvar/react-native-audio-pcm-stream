import type { TurboModule } from "react-native";
import { TurboModuleRegistry } from "react-native";

export interface Spec extends TurboModule {
  getName(): string;

  checkPermission(): Promise<boolean>;

  init(options: Options): Promise<void>;

  start(): Promise<void>;

  stop(): Promise<void>;

  addListener(eventType: string): void;

  removeListeners(count: number): void;
}

export interface Options {
  sampleRate?: number;
  channels?: 1 | 2;
  bitsPerSample?: 8 | 16;
  audioSource?: number;
  bufferSize?: number;
  eventBatchInterval?: number;
}

export default TurboModuleRegistry.getEnforcing<Spec>("RNLiveAudioStream");
