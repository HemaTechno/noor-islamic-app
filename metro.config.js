const { getDefaultConfig } = require('expo/metro-config');
const path = require('path');

const config = getDefaultConfig(__dirname);
config.resolver.assetExts.push('ogg', 'oga');

// Every import of AsyncStorage goes through src/secureStorage.ts (Keystore-sealed values).
// The shim itself imports the real package, so it is the one importer left alone.
const SHIM = path.join(__dirname, 'src', 'secureStorage.ts');
const prev = config.resolver.resolveRequest;
config.resolver.resolveRequest = (context, moduleName, platform) => {
  if (moduleName === '@react-native-async-storage/async-storage' && context.originModulePath !== SHIM) {
    return { type: 'sourceFile', filePath: SHIM };
  }
  return prev ? prev(context, moduleName, platform) : context.resolveRequest(context, moduleName, platform);
};

module.exports = config;
