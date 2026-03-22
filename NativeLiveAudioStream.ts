"use client";

import type { TurboModule } from "react-native";
import { TurboModuleRegistry } from "react-native";

export interface Spec extends TurboModule {
  // Initialize audio recording with options
  init(options: Object): Promise<void>;
  // Start audio recording
  start(): Promise<void>;
  // Stop audio recording
  stop(): Promise<void>;
  // Check RECORD_AUDIO permission status
  checkPermission(): Promise<boolean>;
  // Required for event emitter
  addListener(eventName: string): void;
  removeListeners(count: number): void;
}

export default TurboModuleRegistry.get<Spec>("RNLiveAudioStreamSpec");
