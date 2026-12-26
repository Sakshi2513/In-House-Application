// Things bought on site, and their confirmation.
import { ask } from './jobs'
import { photoLinks, sentProof, type Proof } from './proof'
import { supabase } from './supabase'

export type PaidFrom = 'own_money' | 'supervisor_float'
export const paidFromNames: Record<PaidFrom, string> = { own_money: 'My own money', supervisor_float: 'Paid by my supervisor' }
export const noBillReasons = ['Shop gave none', 'Lost it', 'Other']
const statusNames = { pending: 'Waiting', approved: 'Approved', sent_back: 'Sent back' }

export type Purchase = {
  id: string; item_name: string; quantity: number; unit: string | null; shop_name: string; bill_number: string | null
  amount: number; approved_amount: number | null; paid_from: PaidFrom; no_bill_reason: string | null
  status: keyof typeof statusNames; duplicate_of_id: string | null
  bill: { path: string } | null
  user: { full_name: string; role: string } | null
  visit: { job: { job_code: string } | null } | null
  approvals: { reason: string | null }[]
}
const columns = 'id, item_name, quantity, unit, shop_name, bill_number, amount, approved_amount, paid_from, no_bill_reason, status, duplicate_of_id, '
  + 'bill:files(path), user:profiles!purchases_user_id_fk(full_name, role), visit:site_visits(job:jobs(job_code)), approvals(reason)'

export const purchaseLines = (p: Purchase) => [
  `₹ ${p.amount.toLocaleString('en-IN')} · ${p.quantity} ${p.unit ?? ''}`,
  `${p.shop_name}${p.bill_number ? ` · bill ${p.bill_number}` : ''}`,
  p.paid_from === 'own_money' ? 'Paid with own money' : 'Paid by the supervisor',
  p.no_bill_reason ? `No bill: ${p.no_bill_reason}` : '',
  `${statusNames[p.status]}${p.approved_amount !== null && p.approved_amount !== p.amount ? ` for ₹ ${p.approved_amount.toLocaleString('en-IN')}` : ''}`,
  ...p.approvals.map((a) => a.reason ?? ''),
].filter(Boolean)

export const listMyPurchases = (userId: string) => ask<Purchase[]>(supabase.from('purchases')
  .select(columns).eq('user_id', userId).order('created_at', { ascending: false }).limit(20))

// purchases waiting for this person to decide, with links to the bill photos
export async function listWaitingPurchases(myId: string, isAdmin: boolean) {
  const all = await ask<Purchase[]>(supabase.from('purchases').select(columns).eq('status', 'pending').neq('user_id', myId).order('created_at'))
  // a supervisor's own purchases go to Admin
  const purchases = all.filter((p) => isAdmin || p.user?.role === 'worker')
  const links = await photoLinks(purchases.flatMap((p) => (p.bill ? [p.bill.path] : [])))
  return { purchases, links }
}

export type NewPurchase = {
  visitId: string; item: string; quantity: number; unit: string; shop: string; billNumber: string
  amount: number; paidFrom: PaidFrom; noBillReason: string; photo: Proof | null
}
export const addPurchase = (p: NewPurchase) => ask(supabase.rpc('add_purchase', {
  p_visit: p.visitId, p_item: p.item, p_quantity: p.quantity, p_unit: p.unit, p_shop: p.shop, p_bill_number: p.billNumber,
  p_amount: p.amount, p_paid_from: p.paidFrom, p_no_bill_reason: p.noBillReason, p_photo: p.photo && sentProof(p.photo),
}))

export const reviewPurchase = (id: string, approve: boolean, amount: number | null, reason: string) =>
  ask(supabase.rpc('review_purchase', { p_id: id, p_approve: approve, p_amount: amount, p_reason: reason }))
