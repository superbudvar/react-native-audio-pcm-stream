module.exports = {
  dependency: {
    platforms: {
      android: {
        sourceDir: './android',
        packageImportPath: 'import com.imxiqi.rnliveaudiostream.RNLiveAudioStreamPackage;',
        packageInstance: 'new RNLiveAudioStreamPackage()',
      },
    },
  },
};
