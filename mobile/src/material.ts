// Material taken from the godown for a job, and what came back or was damaged.
import { ask } from './jobs'
import { sentProof, type Proof } from './proof'
import { supabase } from './supabase'

export type Back = 'return' | 'leftover' | 'damaged'
export const backNames: Record<Back, string> = { return: 'Returned', leftover: 'Leftover', damaged: 'Damaged' }
export type Issue = {
  id: string; quantity: number
  item: { name: string; brand: string | null; unit: string }
  material_returns: { id: string; kind: Back; quantity: number; reason: string | null; photo: { path: string } | null }[]
}
export const issueColumns = 'id, quantity, item:items(name, brand, unit), material_returns(id, kind, quantity, reason, photo:files(path))'

export const stillWithYou = (issue: Issue) => issue.quantity - issue.material_returns.reduce((sum, r) => sum + r.quantity, 0)
export const materialLines = (issue: Issue) => [
  `Taken ${issue.quantity} ${issue.item.unit}`,
  ...issue.material_returns.map((r) => `${backNames[r.kind]} ${r.quantity} ${issue.item.unit}${r.reason ? ` · ${r.reason}` : ''}`),
]

// what this person took for the job, on this visit or an earlier one
export const listTaken = (userId: string, jobId: string) => ask<Issue[]>(supabase.from('material_issues')
  .select(`${issueColumns}, visit:site_visits!inner(job_id, user_id)`)
  .eq('visit.user_id', userId).eq('visit.job_id', jobId).order('issued_at'))

export const takeMaterial = (visitId: string, itemId: string, quantity: number) =>
  ask(supabase.rpc('take_material', { p_visit: visitId, p_item: itemId, p_quantity: quantity }))

export const returnMaterial = (visitId: string, issueId: string, kind: Back, quantity: number, reason: string, photo: Proof | null) =>
  ask(supabase.rpc('return_material', { p_visit: visitId, p_issue: issueId, p_kind: kind, p_quantity: quantity, p_reason: reason, p_photo: photo && sentProof(photo) }))
