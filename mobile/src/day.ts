// Start and end of day: the selfie, where it was taken, and today's record.
import * as Crypto from 'expo-crypto'
import * as ImagePicker from 'expo-image-picker'
import * as Location from 'expo-location'
import { supabase } from './supabase'

export type Day = {
  work_date: string; status: 'not_started' | 'working' | 'ended'
  start_at: string | null; start_place: string | null; end_at: string | null; end_place: string | null; hours_worked: number | null
}

const offline = 'Could not do this. Check the internet and try again.'

const localDate = (now = new Date()) => `${now.getFullYear()}-${String(now.getMonth() + 1).padStart(2, '0')}-${String(now.getDate()).padStart(2, '0')}`

// The day that is still open, else today's; null when today has not started.
export async function loadDay(userId: string): Promise<Day | null> {
  const { data, error } = await supabase.from('attendance')
    .select('work_date, status, start_at, start_place, end_at, end_place, hours_worked')
    .eq('user_id', userId).order('work_date', { ascending: false }).limit(1).maybeSingle()
  if (error) throw new Error(offline)
  const day = data as Day | null
  return day && (day.status === 'working' || day.work_date === localDate()) ? day : null
}

export class PermissionOff extends Error {}

// Takes the selfie and the place, uploads the photo and gives back what the server needs. Null if the camera was closed.
async function capture(userId: string) {
  const camera = await ImagePicker.requestCameraPermissionsAsync()
  const location = await Location.requestForegroundPermissionsAsync()
  if (!camera.granted || !location.granted) throw new PermissionOff('Allow camera and location in the phone settings, then try again.')

  const shot = await ImagePicker.launchCameraAsync({ mediaTypes: ['images'], cameraType: ImagePicker.CameraType.front, quality: 0.4 })
  if (shot.canceled) return null

  const position = await Location.getCurrentPositionAsync({ accuracy: Location.Accuracy.Balanced }).catch(() => {
    throw new Error('Location is off. Turn on location and try again.')
  })
  const { latitude, longitude, accuracy } = position.coords
  // the place name is only for reading; the day is saved without it if the phone cannot tell
  const [address] = await Location.reverseGeocodeAsync({ latitude, longitude }).catch(() => [])
  const place = [address?.district ?? address?.street, address?.city].filter(Boolean).join(', ')

  const bytes = await (await fetch(shot.assets[0].uri)).arrayBuffer()
  const digest = await Crypto.digest(Crypto.CryptoDigestAlgorithm.SHA256, bytes)
  const sha256 = Array.from(new Uint8Array(digest), (b) => b.toString(16).padStart(2, '0')).join('')
  const path = `${userId}/${Date.now()}.jpg`
  const { error } = await supabase.storage.from('proofs').upload(path, bytes, { contentType: 'image/jpeg' })
  if (error) throw new Error(offline)

  return {
    photo: { p_path: path, p_size: bytes.byteLength, p_sha256: sha256, p_lat: latitude, p_lng: longitude, p_place: place || null, p_mocked: !!position.mocked },
    accuracy,
  }
}

async function save(name: 'start_day' | 'end_day', args: object) {
  const { error } = await supabase.rpc(name, args)
  if (error) throw new Error(error.code === 'P0001' ? error.message : offline)
}

export async function startDay(userId: string) {
  const taken = await capture(userId)
  if (taken) await save('start_day', { ...taken.photo, p_accuracy: taken.accuracy === null ? null : Math.min(taken.accuracy, 999999) })
}

export async function endDay(userId: string) {
  const taken = await capture(userId)
  if (taken) await save('end_day', taken.photo)
}
