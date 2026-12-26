// The sites given to a person, and arriving at and leaving them.
import { ask, type Job } from './jobs'
import { currentPlace } from './place'
import { supabase } from './supabase'

export type Site = Pick<Job, 'id' | 'job_code' | 'status'> & { site: { name: string; address: string }; work_type: { name: string } }
export type Visit = {
  id: string; job_id: string; arrived_at: string; left_at: string | null; is_far: boolean
  work_logs: { id: string }[]; problems: { id: string }[]
}

// the access rules give a worker only assigned jobs, and a supervisor only their own
export const listSites = () => ask<Site[]>(supabase.from('jobs')
  .select('id, job_code, status, site:client_sites(name, address), work_type:work_types(name)')
  .in('status', ['new', 'running']).order('created_at'))

export const listVisits = (userId: string) => ask<Visit[]>(supabase.from('site_visits')
  .select('id, job_id, arrived_at, left_at, is_far, work_logs(id), problems(id)').eq('user_id', userId)
  .gt('arrived_at', new Date(Date.now() - 86_400_000).toISOString()).order('arrived_at'))

// Gives the distance in metres when it is far and a reason is needed; otherwise the arrival is saved.
export async function arrive(jobId: string, reason: string) {
  const { latitude, longitude, mocked } = await currentPlace()
  return ask<number | null>(supabase.rpc('arrive', { p_job: jobId, p_lat: latitude, p_lng: longitude, p_reason: reason, p_mocked: mocked }))
}

export const leaveSite = (visitId: string, finished: boolean) => ask(supabase.rpc('leave_site', { p_visit: visitId, p_finished: finished }))

export async function setSiteLocation(jobId: string) {
  const { latitude, longitude, mocked } = await currentPlace()
  if (mocked) throw new Error('Turn off fake location and try again')
  await ask(supabase.rpc('set_site_location', { p_job: jobId, p_lat: latitude, p_lng: longitude }))
}

export type JobDetails = {
  job_code: string; site: string; address: string; work_type: string; description: string | null
  customer: string; customer_phone: string; lat: number | null; lng: number | null
  supervisor: string | null; supervisor_phone: string | null; team: string[]
}
export const loadJobDetails = (jobId: string) => ask<JobDetails | null>(supabase.rpc('job_details', { p_job: jobId }))
