// Work types, clients, sites, jobs and their teams.
import { supabase } from './supabase'

// Gives back the data, or throws a message ready to show.
export async function ask<T>(query: PromiseLike<{ data: unknown; error: { code?: string; message: string } | null }>) {
  const { data, error } = await query
  if (!error) return data as T
  if (error.code === 'P0001') throw new Error(error.message)
  if (error.code === '23505') throw new Error('This is already added')
  throw new Error('Could not do this. Check the internet and try again.')
}

export type WorkType = { id: string; name: string; default_unit: string }
export type Client = { id: string; name: string; phone: string; client_sites: { id: string; name: string; address: string }[] }
export type Job = {
  id: string; job_code: string; sales_order_no: string | null; status: 'new' | 'running' | 'on_hold' | 'cancelled' | 'finished'
  job_value: number | null; source: 'inspection_app' | 'admin'
  client: { name: string } | null; site: { name: string; address: string; location: string | null }; work_type: { name: string }; supervisor: { full_name: string } | null
}

export const statusNames: Record<Job['status'], string> = { new: 'New', running: 'Active', on_hold: 'On hold', cancelled: 'Cancelled', finished: 'Finished' }
export const rupees = (value: number) => `₹ ${value.toLocaleString('en-IN')}`

export const listWorkTypes = () => ask<WorkType[]>(supabase.from('work_types').select('id, name, default_unit').eq('is_active', true).order('name'))
export const addWorkType = (name: string, unit: string) => ask(supabase.from('work_types').insert({ name, default_unit: unit }))

export const listClients = () => ask<Client[]>(supabase.from('clients').select('id, name, phone, client_sites(id, name, address)').eq('is_active', true).order('name'))
export const addClient = (name: string, phone: string, siteName: string, address: string) =>
  ask(supabase.rpc('add_client', { p_name: name, p_phone: phone, p_site_name: siteName, p_address: address }))
export const addSite = (clientId: string, name: string, address: string) => ask(supabase.from('client_sites').insert({ client_id: clientId, name, address }))

const jobColumns = 'id, job_code, sales_order_no, status, job_value, source, client:clients(name), site:client_sites(name, address, location), work_type:work_types(name), supervisor:profiles!jobs_supervisor_id_fk(full_name)'
export const listJobs = () => ask<Job[]>(supabase.from('jobs').select(jobColumns).order('created_at', { ascending: false }))
export const loadJob = (id: string) => ask<Job>(supabase.from('jobs').select(jobColumns).eq('id', id).single())

export const addJob = (job: { salesOrderNo: string; clientId: string; siteId: string; workTypeId: string; supervisorId: string; value: number }) =>
  ask(supabase.from('jobs').insert({
    sales_order_no: job.salesOrderNo, client_id: job.clientId, site_id: job.siteId,
    work_type_id: job.workTypeId, supervisor_id: job.supervisorId, job_value: job.value, source: 'admin',
  }))

export type Member = { id: string; worker_id: string }
export const listTeam = (jobId: string) => ask<Member[]>(supabase.from('job_assignments').select('id, worker_id').eq('job_id', jobId).is('removed_at', null))
export const addToTeam = (jobId: string, workerId: string, byId: string) =>
  ask(supabase.from('job_assignments').insert({ job_id: jobId, worker_id: workerId, assigned_by: byId, assigned_at: new Date().toISOString() }))
export const removeFromTeam = (assignmentId: string, byId: string) =>
  ask(supabase.from('job_assignments').update({ removed_at: new Date().toISOString(), removed_by: byId }).eq('id', assignmentId))
