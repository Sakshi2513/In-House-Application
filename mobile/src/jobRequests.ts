// Asking to work on another job, and deciding on such requests.
import { ask } from './jobs'
import { supabase } from './supabase'

export type OtherJob = { id: string; job_code: string; site: string; work_type: string }
export const requestStatusNames = { pending: 'Waiting', approved: 'Accepted', rejected: 'Not accepted' }
export type MyRequest = { id: string; job_code: string; site: string; status: keyof typeof requestStatusNames; reject_reason: string | null; created_at: string }
export type WaitingRequest = { id: string; full_name: string; job_code: string; site: string; reason: string; created_at: string }

export const listOtherJobs = () => ask<OtherJob[]>(supabase.rpc('other_jobs'))
export const listMyRequests = () => ask<MyRequest[]>(supabase.rpc('my_job_requests'))
export const askJob = (jobId: string, reason: string) => ask(supabase.rpc('ask_job', { p_job: jobId, p_reason: reason }))
export const listWaitingRequests = () => ask<WaitingRequest[]>(supabase.rpc('waiting_job_requests'))
export const decideRequest = (id: string, accept: boolean, reason: string) =>
  ask(supabase.rpc('decide_job_request', { p_id: id, p_accept: accept, p_reason: reason }))
