// Work done and problems at a site.
import { ask } from './jobs'
import type { Proof } from './proof'
import { supabase } from './supabase'

export type WorkStatus = 'finished' | 'partly' | 'blocked'
export const workStatusNames: Record<WorkStatus, string> = { finished: 'Finished', partly: 'Partly', blocked: 'Blocked' }
export const problemCategories = ['Customer', 'Site', 'Material', 'Safety'] as const
export type ProblemCategory = (typeof problemCategories)[number]

// what the server keeps about a photo
const sent = ({ path, size, sha256, lat, lng }: Proof) => ({ path, size, sha256, lat, lng })

export const saveWork = (visitId: string, workTypeId: string, description: string, quantity: number, status: WorkStatus, photos: Proof[]) =>
  ask(supabase.rpc('save_work', { p_visit: visitId, p_work_type: workTypeId, p_description: description, p_quantity: quantity, p_status: status, p_photos: photos.map(sent) }))

export const reportProblem = (visitId: string, category: ProblemCategory, description: string, stopsWork: boolean, photo: Proof | null) =>
  ask(supabase.rpc('report_problem', { p_visit: visitId, p_category: category, p_description: description, p_stops_work: stopsWork, p_photo: photo && sent(photo) }))

export type VisitRecord = {
  id: string; arrived_at: string; user: { full_name: string } | null
  work_logs: { id: string; description: string; quantity: number; unit: string; work_status: WorkStatus; work_type: { name: string }; work_log_photos: { file: { path: string } | null }[] }[]
  problems: { id: string; category: string; description: string; stops_work: boolean; photo: { path: string } | null }[]
}

// Every visit to a job that has something written, newest first, with links to its photos that work for one hour.
export async function loadSiteRecords(jobId: string) {
  const all = await ask<VisitRecord[]>(supabase.from('site_visits')
    .select('id, arrived_at, user:profiles!site_visits_user_id_fk(full_name), work_logs(id, description, quantity, unit, work_status, work_type:work_types(name), work_log_photos(file:files(path))), problems(id, category, description, stops_work, photo:files(path))')
    .eq('job_id', jobId).order('arrived_at', { ascending: false }))
  const visits = all.filter((v) => v.work_logs.length || v.problems.length)
  const paths = visits.flatMap((v) => [
    ...v.work_logs.flatMap((w) => w.work_log_photos.map((p) => p.file?.path)),
    ...v.problems.map((p) => p.photo?.path),
  ]).filter((path): path is string => !!path)
  const links: Record<string, string> = {}
  if (paths.length) {
    const { data, error } = await supabase.storage.from('proofs').createSignedUrls(paths, 3600)
    if (error) throw new Error('Could not load the photos. Check the internet and try again.')
    for (const file of data) if (file.path && file.signedUrl) links[file.path] = file.signedUrl
  }
  return { visits, links }
}
