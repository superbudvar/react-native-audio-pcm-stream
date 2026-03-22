module.exports = {
  dependency: {
    platforms: {
      android: {
        sourceDir: './android',
        packageImportPath: 'import com.fugood.rnaudiopcm.RNLiveAudioStreamPackage;',
        packageInstance: 'new RNLiveAudioStreamPackage()',
      },
    },
  },
};
