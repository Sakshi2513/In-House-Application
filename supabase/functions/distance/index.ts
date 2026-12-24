// Works out the road distance of a finished journey. The app never sends kilometres.
import { readId } from '../_shared/rules.ts'
import { asCaller, db, reply, serve } from '../_shared/server.ts'
import { roadKm } from './ola.ts'

serve(async (body, req) => {
  const id = readId(body.id)
  if (!id) return reply(400, { error: 'Choose a journey' })

  // asked as the caller, so the database's access rules decide who may
  const { data } = await asCaller(req).rpc('journey_ends', { p_id: id })
  const ends = data?.[0]
  if (!ends) return reply(409, { error: 'This journey does not need a distance' })

  let km: number | null = null
  let failure: string | null = null
  try {
    km = await roadKm({ lat: ends.from_lat, lng: ends.from_lng }, { lat: ends.to_lat, lng: ends.to_lng })
  } catch (error) {
    failure = (error as Error).message
    console.error(failure)
  }
  const { error } = await db.rpc('set_journey_distance', { p_id: id, p_km: km, p_error: failure })
  if (error) throw error
  return failure ? reply(502, { error: 'Could not calculate the distance. Try again later.' }) : reply(200, { km })
})
