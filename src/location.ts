import * as Location from 'expo-location';
import AsyncStorage from '@react-native-async-storage/async-storage';

export type Coords = { latitude: number; longitude: number };
const CAIRO: Coords = { latitude: 30.0444, longitude: 31.2357 };
const KEY = 'last-coords';

/** Works offline: GPS does not need internet. Falls back to last saved place, then Cairo. */
export async function getCoords(): Promise<{ coords: Coords; source: 'gps' | 'saved' | 'default' }> {
  try {
    const { status } = await Location.requestForegroundPermissionsAsync();
    if (status === 'granted') {
      let pos = await Location.getLastKnownPositionAsync();
      if (!pos) pos = await Location.getCurrentPositionAsync({ accuracy: Location.Accuracy.Balanced });
      const coords = { latitude: pos.coords.latitude, longitude: pos.coords.longitude };
      await AsyncStorage.setItem(KEY, JSON.stringify(coords));
      return { coords, source: 'gps' };
    }
  } catch {}
  const saved = await AsyncStorage.getItem(KEY);
  if (saved) return { coords: JSON.parse(saved), source: 'saved' };
  return { coords: CAIRO, source: 'default' };
}
