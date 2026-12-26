// Journeys: a photo and place at start and at end; the server gets the road distance.
import { call } from './account'
import { ask } from './jobs'
import { sentProof, takeProof, type Proof } from './proof'
import { supabase } from './supabase'

export type Vehicle = 'own_scooter' | 'own_bike' | 'company' | 'hired'
export const vehicleNames: Record<Vehicle, string> = { own_scooter: 'My scooter', own_bike: 'My bike', company: 'Company vehicle', hired: 'Hired ride' }
export type PayMode = 'cash' | 'upi' | 'card' | 'bank'
export const payModeNames: Record<PayMode, string> = { cash: 'Cash', upi: 'UPI', card: 'Card', bank: 'Bank' }
export type CompanyVehicle = { id: string; reg_number: string; name: string }

export type Journey = {
  id: string; user_id: string; vehicle_type: Vehicle; fare_amount: number | null; from_label: string; to_label: string; started_at: string; start_place: string | null
  ended_at: string | null; end_place: string | null; distance_km: number | null; ta_rate: number | null; toll_amount: number; amount: number | null
  claim_status: 'submitted' | 'approved' | 'paid' | 'rejected'; reject_reason: string | null; closed_by: string | null
  vehicle: { reg_number: string } | null; companions: { id: string; name: string; contact_number: string | null }[]
  fuel: { id: string; litres: number; amount: number; odometer_km: number; pay_mode: PayMode; bill: { path: string } | null }[]; fare_photo: { path: string } | null
  user: { full_name: string; role: string } | null; start_photo: { path: string } | null; end_photo: { path: string } | null; flags: string[]
}

export const statusNames: Record<Journey['claim_status'], string> = { submitted: 'Waiting for approval', approved: 'Approved', paid: 'Paid', rejected: 'Rejected' }
export const flagNames: Record<string, string> = {
  weak_gps: 'Weak GPS', late_or_wrong_clock: 'Phone clock is wrong', almost_no_movement: 'Almost no movement', too_fast: 'Too fast to be believed',
  location_jump: 'Started far from the last journey’s end', left_open: 'Open for more than 12 hours', night_start: 'Started at night',
}

const columns = 'id, user_id, vehicle_type, fare_amount, vehicle:vehicles(reg_number), companions:journey_companions(id, name, contact_number), '
  + 'fuel:fuel_entries(id, litres, amount, odometer_km, pay_mode, bill:files(path)), fare_photo:files!journeys_fare_file_id_fk(path), from_label, to_label, started_at, start_place, ended_at, end_place, distance_km, ta_rate, toll_amount, amount, claim_status, reject_reason, closed_by, '
  + 'user:profiles!journeys_user_id_fk(full_name, role), start_photo:files!journeys_start_photo_file_id_fk(path), end_photo:files!journeys_end_photo_file_id_fk(path), flags:journey_flags'

export const listMyJourneys = (userId: string) =>
  ask<Journey[]>(supabase.from('journeys').select(columns).eq('user_id', userId).order('started_at', { ascending: false }).limit(30))

// open and waiting journeys of other people that the access rules let the caller see
export const listWaitingJourneys = (myId: string) =>
  ask<Journey[]>(supabase.from('journeys').select(columns).neq('user_id', myId).eq('claim_status', 'submitted').order('started_at'))

// the photo, place and phone time that start and end both send; null if the camera was closed
async function checkIn(userId: string) {
  const shot = await takeProof(userId, 'back')
  if (!shot) return null
  const { path, size, sha256, lat, lng, accuracy, place, mocked } = shot
  return { p_path: path, p_size: size, p_sha256: sha256, p_lat: lat, p_lng: lng, p_accuracy: accuracy, p_place: place, p_mocked: mocked, p_device_time: new Date().toISOString() }
}

export type Trip = { jobId: string | null; from: string; to: string; vehicle: Vehicle; vehicleId: string | null; withName: string; withPhone: string }

export async function startJourney(userId: string, trip: Trip) {
  const here = await checkIn(userId)
  if (!here) return false
  await ask(supabase.rpc('start_journey', {
    p_job: trip.jobId, p_vehicle: trip.vehicle, p_from: trip.from, p_to: trip.to, p_vehicle_id: trip.vehicleId,
    p_with_name: trip.withName, p_with_phone: trip.withPhone, ...here,
  }))
  return true
}

export const listVehicles = () => ask<CompanyVehicle[]>(supabase.from('vehicles').select('id, reg_number, name').eq('ownership', 'company').eq('is_active', true).order('name'))
export const addVehicle = (regNumber: string, name: string) => ask(supabase.from('vehicles').insert({ reg_number: regNumber, name, ownership: 'company' }))

export const setFare = (id: string, amount: number, photo: Proof) => ask(supabase.rpc('set_fare', { p_id: id, p_amount: amount, p_photo: sentProof(photo) }))
export const addFuel = (id: string, litres: number, amount: number, odometer: number, payMode: PayMode, photo: Proof) =>
  ask(supabase.rpc('add_fuel', { p_journey: id, p_litres: litres, p_amount: amount, p_odometer: odometer, p_pay_mode: payMode, p_photo: sentProof(photo) }))

export const calculateDistance = (id: string) => call('distance', { id })

// The journey is saved even if the distance cannot be worked out; it can be asked for again.
export async function endJourney(userId: string) {
  const here = await checkIn(userId)
  if (!here) return
  const id = await ask<string>(supabase.rpc('end_journey', here))
  await calculateDistance(id)
}

export const cancelJourney = () => ask(supabase.rpc('cancel_journey'))
export const closeJourney = (id: string, reason: string) => ask(supabase.rpc('close_journey', { p_id: id, p_reason: reason }))
export const setToll = (id: string, amount: number) => ask(supabase.rpc('set_toll', { p_id: id, p_amount: amount }))
export const reviewJourney = (id: string, approve: boolean, reason: string) =>
  ask(supabase.rpc('review_journey', { p_id: id, p_approve: approve, p_reason: reason }))
