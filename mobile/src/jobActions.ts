// Changing a job's state, extra work found on it, and handing it over.
import { ask, type Job } from './jobs'
import { photoLinks, sentProof, type Proof } from './proof'
import { supabase } from './supabase'

export type ReopenWhy = 'repeat_work' | 'complaint' | 'other'
export const reopenNames: Record<ReopenWhy, string> = { repeat_work: 'Repeat work', complaint: 'Complaint', other: 'Other' }
export const extraStatusNames = { sent_to_admin: 'Waiting for Admin', approved: 'Approved', declined: 'Declined' }

export type Extra = {
  id: string; description: string; amount: number; status: keyof typeof extraStatusNames; decision_note: string | null
  photo: { path: string } | null; job: { job_code: string } | null; reporter: { full_name: string } | null
}
export type Handover = { id: string; reason: string; job: { job_code: string } | null; from: { full_name: string } | null; to: { full_name: string } | null }

const extraColumns = 'id, description, amount, status, decision_note, photo:files(path), job:jobs(job_code), reporter:profiles!job_extras_reported_by_fk(full_name)'

export const setJobStatus = (jobId: string, status: Job['status'], reason: string) =>
  ask(supabase.rpc('set_job_status', { p_job: jobId, p_status: status, p_reason: reason }))
export const reopenJob = (jobId: string, why: ReopenWhy, note: string) => ask(supabase.rpc('reopen_job', { p_job: jobId, p_why: why, p_note: note }))

export const listExtras = (jobId: string) => ask<Extra[]>(supabase.from('job_extras').select(extraColumns).eq('job_id', jobId).order('created_at'))
export const addExtra = (jobId: string, description: string, amount: number, photo: Proof | null) =>
  ask(supabase.rpc('add_extra_work', { p_job: jobId, p_description: description, p_amount: amount, p_photo: photo && sentProof(photo) }))

export const listSupervisors = () => ask<{ id: string; full_name: string }[]>(supabase.rpc('supervisors'))
export const askHandover = (jobId: string, toId: string, reason: string) => ask(supabase.rpc('request_handover', { p_job: jobId, p_to: toId, p_reason: reason }))
export async function handoverWaiting(jobId: string) {
  const rows = await ask<{ id: string }[]>(supabase.from('job_handovers').select('id').eq('job_id', jobId).eq('status', 'pending'))
  return rows.length > 0
}

// what Admin still has to decide
export async function listAdminRequests() {
  const [extras, handovers] = await Promise.all([
    ask<Extra[]>(supabase.from('job_extras').select(extraColumns).eq('status', 'sent_to_admin').order('created_at')),
    ask<Handover[]>(supabase.from('job_handovers')
      .select('id, reason, job:jobs(job_code), from:profiles!job_handovers_from_supervisor_id_fk(full_name), to:profiles!job_handovers_to_supervisor_id_fk(full_name)')
      .eq('status', 'pending').order('created_at')),
  ])
  return { extras, handovers, links: await photoLinks(extras.flatMap((e) => (e.photo ? [e.photo.path] : []))) }
}
export const decideExtra = (id: string, approve: boolean, note: string) => ask(supabase.rpc('decide_extra_work', { p_id: id, p_approve: approve, p_note: note }))
export const decideHandover = (id: string, approve: boolean) => ask(supabase.rpc('decide_handover', { p_id: id, p_approve: approve }))
