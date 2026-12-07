// adhan_8-10 and iqama_1 are the owner's own recordings, rebuilt from the base64 chunks in assets/b64 by scripts/assemble-sounds.mjs
// before the JS bundle is built (CI runs it first).
export const PREVIEW: Record<string, any> = {
  adhan_8: require('../assets/sounds/adhan_8.mp3'),
  adhan_9: require('../assets/sounds/adhan_9.mp3'),
  adhan_10: require('../assets/sounds/adhan_10.mp3'),
  iqama_1: require('../assets/sounds/iqama_1.mp3'),
  dhikr_1: require('../assets/sounds/dhikr_1.mp3'),
  dhikr_2: require('../assets/sounds/dhikr_2.mp3'),
  dhikr_3: require('../assets/sounds/dhikr_3.mp3'),
  success: require('../assets/sounds/success.wav'),
};
