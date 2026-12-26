// A photo taken as proof: where it was taken, its fingerprint, and the upload.
import * as Crypto from 'expo-crypto'
import * as ImagePicker from 'expo-image-picker'
import { askLocation, currentPlace, PermissionOff } from './place'
import { supabase } from './supabase'

// Null if the camera was closed. `uri` shows the photo on the phone.
export async function takeProof(userId: string, side: 'front' | 'back') {
  const camera = await ImagePicker.requestCameraPermissionsAsync()
  if (!camera.granted) throw new PermissionOff('Allow the camera in the phone settings, then try again.')
  await askLocation()

  const cameraType = side === 'front' ? ImagePicker.CameraType.front : ImagePicker.CameraType.back
  const shot = await ImagePicker.launchCameraAsync({ mediaTypes: ['images'], cameraType, quality: 0.4 })
  if (shot.canceled) return null

  const { latitude, longitude, accuracy, place, mocked } = await currentPlace()
  const { uri } = shot.assets[0]
  const bytes = await (await fetch(uri)).arrayBuffer()
  const digest = await Crypto.digest(Crypto.CryptoDigestAlgorithm.SHA256, bytes)
  const sha256 = Array.from(new Uint8Array(digest), (b) => b.toString(16).padStart(2, '0')).join('')
  const path = `${userId}/${Date.now()}.jpg`
  const { error } = await supabase.storage.from('proofs').upload(path, bytes, { contentType: 'image/jpeg' })
  if (error) throw new Error('Could not do this. Check the internet and try again.')

  return { uri, path, size: bytes.byteLength, sha256, lat: latitude, lng: longitude, accuracy, place, mocked }
}

export type Proof = NonNullable<Awaited<ReturnType<typeof takeProof>>>

// what the server keeps about a photo
export const sentProof = ({ path, size, sha256, lat, lng }: Proof) => ({ path, size, sha256, lat, lng })

// Links to stored photos that work for one hour, by path.
export async function photoLinks(paths: string[]) {
  const links: Record<string, string> = {}
  if (!paths.length) return links
  const { data, error } = await supabase.storage.from('proofs').createSignedUrls(paths, 3600)
  if (error) throw new Error('Could not load the photos. Check the internet and try again.')
  for (const file of data) if (file.path && file.signedUrl) links[file.path] = file.signedUrl
  return links
}
