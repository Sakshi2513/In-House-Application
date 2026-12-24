// Shared by the functions: database client and request handling.
import { createClient } from 'npm:@supabase/supabase-js@2'

const cors = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
}

export const reply = (status: number, body: unknown) =>
  new Response(JSON.stringify(body), { status, headers: { ...cors, 'Content-Type': 'application/json' } })

// Supabase gives each kind of key as a list by name; the project's first one is called default.
const client = (keys: 'SUPABASE_SECRET_KEYS' | 'SUPABASE_PUBLISHABLE_KEYS') =>
  createClient(Deno.env.get('SUPABASE_URL')!, JSON.parse(Deno.env.get(keys)!).default,
    { auth: { persistSession: false, autoRefreshToken: false } })

// Full access: never hand this key or client to an app.
export const db = client('SUPABASE_SECRET_KEYS')
// A fresh public client for each sign-in, so one person's session never leaks into another request.
export const publicClient = () => client('SUPABASE_PUBLISHABLE_KEYS')

// acts with the caller's own sign-in, so the access rules apply to them
export const asCaller = (req: Request) =>
  createClient(Deno.env.get('SUPABASE_URL')!, JSON.parse(Deno.env.get('SUPABASE_PUBLISHABLE_KEYS')!).default, {
    auth: { persistSession: false, autoRefreshToken: false },
    global: { headers: { Authorization: req.headers.get('Authorization') ?? '' } },
  })

export const BAN_OFF = 'none'
export const BAN_LOCKED = '15m'
export const BAN_SWITCHED_OFF = '876000h'

export type Body = Record<string, unknown>

export function serve(handle: (body: Body, req: Request) => Promise<Response>) {
  Deno.serve(async (req) => {
    if (req.method === 'OPTIONS') return new Response('ok', { headers: cors })
    if (req.method !== 'POST') return reply(405, { error: 'Method not allowed' })
    try {
      const body = await req.json().catch(() => ({}))
      return await handle(body ?? {}, req)
    } catch (error) {
      console.error((error as Error).message)
      return reply(500, { error: 'Something went wrong. Try again.' })
    }
  })
}
