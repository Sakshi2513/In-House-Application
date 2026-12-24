// Road distance from Ola Maps. The API key is a Supabase secret and never reaches the app.
export type Point = { lat: number; lng: number }

export async function roadKm(from: Point, to: Point): Promise<number> {
  const key = Deno.env.get('IN HOUSE APP ROUTE VERIFICATION OLA API KEY')
  if (!key) throw new Error('Ola Maps key is not configured')
  const url = `https://api.olamaps.io/routing/v1/directions/basic?origin=${from.lat},${from.lng}&destination=${to.lat},${to.lng}`
  const response = await fetch(`${url}&api_key=${encodeURIComponent(key)}`, {
    method: 'POST',
    headers: { 'X-Request-Id': crypto.randomUUID() },
    signal: AbortSignal.timeout(8000),
  }).catch(() => {
    // The original message contains the address, which includes the key.
    throw new Error('Ola Maps did not respond')
  })
  if (!response.ok) throw new Error(`Ola Maps returned ${response.status}`)
  const data = await response.json()
  const legs: { distance?: number }[] = data.routes?.[0]?.legs ?? []
  if (!legs.length) throw new Error('No road route found')
  const metres = legs.reduce((sum, leg) => sum + Number(leg.distance ?? 0), 0)
  return Math.round(metres / 10) / 100
}
