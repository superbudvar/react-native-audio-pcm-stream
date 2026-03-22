const { NativeModules, NativeEventEmitter } = require("react-native");
const { RNLiveAudioStreamSpec } = NativeModules;

let EventEmitter = null;
if (RNLiveAudioStreamSpec) {
  EventEmitter = new NativeEventEmitter(RNLiveAudioStreamSpec);
}

const AudioRecord = {};

AudioRecord.init = (options) => RNLiveAudioStreamSpec.init(options);
AudioRecord.start = () => RNLiveAudioStreamSpec.start();
AudioRecord.stop = () => RNLiveAudioStreamSpec.stop();
AudioRecord.checkPermission = () => RNLiveAudioStreamSpec.checkPermission();
AudioRecord.hasPermission = () => RNLiveAudioStreamSpec.checkPermission();

AudioRecord.on = (event, callback) => {
  if (!EventEmitter) {
    throw new Error("RNLiveAudioStreamSpec native module not available");
  }
  const nativeEvent = event === "data" ? "data" : event;
  return EventEmitter.addListener(nativeEvent, callback);
};

module.exports = AudioRecord;
module.exports.default = AudioRecord;
