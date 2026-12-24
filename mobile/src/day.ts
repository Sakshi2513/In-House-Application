// Start and end of day: the selfie, where it was taken, and today's record.
import { askLocation, currentPlace, PermissionOff } from './place'
import * as Crypto from 'expo-crypto'
import * as ImagePicker from 'expo-image-picker'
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

// Takes the selfie and the place, uploads the photo and gives back what the server needs. Null if the camera was closed.
async function capture(userId: string) {
  const camera = await ImagePicker.requestCameraPermissionsAsync()
  if (!camera.granted) throw new PermissionOff('Allow the camera in the phone settings, then try again.')
  await askLocation()

  const shot = await ImagePicker.launchCameraAsync({ mediaTypes: ['images'], cameraType: ImagePicker.CameraType.front, quality: 0.4 })
  if (shot.canceled) return null

  const { latitude, longitude, accuracy, place, mocked } = await currentPlace()

  const bytes = await (await fetch(shot.assets[0].uri)).arrayBuffer()
  const digest = await Crypto.digest(Crypto.CryptoDigestAlgorithm.SHA256, bytes)
  const sha256 = Array.from(new Uint8Array(digest), (b) => b.toString(16).padStart(2, '0')).join('')
  const path = `${userId}/${Date.now()}.jpg`
  const { error } = await supabase.storage.from('proofs').upload(path, bytes, { contentType: 'image/jpeg' })
  if (error) throw new Error(offline)

  return {
    photo: { p_path: path, p_size: bytes.byteLength, p_sha256: sha256, p_lat: latitude, p_lng: longitude, p_place: place, p_mocked: mocked },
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
  // checked before the camera opens, so no selfie is taken for nothing
  const { data } = await supabase.from('site_visits').select('id').eq('user_id', userId).is('left_at', null)
    .gt('arrived_at', new Date(Date.now() - 86_400_000).toISOString()).limit(1)
  if (data?.length) throw new Error('Leave the site first')
  const taken = await capture(userId)
  if (taken) await save('end_day', taken.photo)
}
