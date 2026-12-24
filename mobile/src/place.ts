// Where the phone is now.
import * as Location from 'expo-location'

export class PermissionOff extends Error {}

export async function askLocation() {
  const location = await Location.requestForegroundPermissionsAsync()
  if (!location.granted) throw new PermissionOff('Allow location in the phone settings, then try again.')
}

export async function currentPlace() {
  await askLocation()
  const position = await Location.getCurrentPositionAsync({ accuracy: Location.Accuracy.Balanced }).catch(() => {
    throw new Error('Location is off. Turn on location and try again.')
  })
  const { latitude, longitude, accuracy } = position.coords
  // the place name is only for reading; things are saved without it if the phone cannot tell
  const [address] = await Location.reverseGeocodeAsync({ latitude, longitude }).catch(() => [])
  const place = [address?.district ?? address?.street, address?.city].filter(Boolean).join(', ') || null
  return { latitude, longitude, accuracy, place, mocked: !!position.mocked }
}
