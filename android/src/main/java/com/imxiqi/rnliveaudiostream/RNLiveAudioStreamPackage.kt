package com.imxiqi.rnliveaudiostream

import com.facebook.react.bridge.ReactApplicationContext
import com.facebook.react.bridge.UIManagerModule
import com.facebook.react.uimanager.ViewManagerResolver

class RNLiveAudioStreamPackage : NativeLiveAudioStreamSpecPackage {
  override fun getModule(name: String, reactContext: ReactApplicationContext): Any? {
    return if (name == RNLiveAudioStreamModule.NAME) {
      RNLiveAudioStreamModule(reactContext)
    } else {
      null
    }
  }

  override fun getReactModuleInfoProvider(): ViewManagerResolver {
    return ViewManagerResolver { emptyList() }
  }
}
