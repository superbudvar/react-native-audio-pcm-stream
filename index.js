const { NativeModules, NativeEventEmitter } = require('react-native');
const { RNLiveAudioStream } = NativeModules;

let EventEmitter = null;
if (RNLiveAudioStream) {
  EventEmitter = new NativeEventEmitter(RNLiveAudioStream);
}

const AudioRecord = {};

AudioRecord.init = (options) => RNLiveAudioStream.init(options);
AudioRecord.start = () => RNLiveAudioStream.start();
AudioRecord.stop = () => RNLiveAudioStream.stop();
AudioRecord.checkPermission = () => RNLiveAudioStream.checkPermission();
AudioRecord.hasPermission = () => RNLiveAudioStream.hasPermission();

AudioRecord.on = (event, callback) => {
  if (!EventEmitter) {
    throw new Error('RNLiveAudioStream native module not available');
  }
  const nativeEvent = event === 'data' ? 'data' : event;
  EventEmitter.removeAllListeners(nativeEvent);
  return EventEmitter.addListener(nativeEvent, callback);
};

module.exports = AudioRecord;
module.exports.default = AudioRecord;
