// The office money a supervisor holds, and paying outsourced labour from it.
import { ask } from './jobs'
import { sentProof, type Proof } from './proof'
import { supabase } from './supabase'

export type Holder = { supervisor_id: string; full_name: string; balance: number; limit_amount: number | null }
export type PayMode = 'cash' | 'upi' | 'bank'
export const payModeNames: Record<PayMode, string> = { cash: 'Cash', upi: 'UPI', bank: 'Bank' }
export const noBillReasons = ['Shop gave none', 'Lost it', 'Other']

export type Entry = {
  id: string; kind: 'given' | 'spent' | 'returned' | 'handover_in' | 'handover_out' | 'reversal'; amount: number
  purpose: string | null; pay_mode: PayMode | null; txn_date: string; received_at: string | null; not_received_at: string | null
  no_bill_reason: string | null; job: { job_code: string } | null
}
export const entryNames: Record<Entry['kind'], string> = {
  given: 'Given', spent: 'Spent', returned: 'Returned', handover_in: 'Handed to you', handover_out: 'Handed over', reversal: 'Taken back',
}
export type FloatRequest = {
  id: string; amount: number; approved_amount: number | null; reason: string; status: 'pending' | 'approved' | 'rejected'
  created_at: string; job: { job_code: string } | null; account: { supervisor_id: string }
  money: { not_received_at: string | null; received_at: string | null }[]
}
export type UnpaidDay = {
  id: string; job_id: string; job_code: string; person_id: string; full_name: string; work_date: string
  mark: 'full' | 'half' | 'hours'; hours: number | null; wage_amount: number; work_done: string | null
}
export type Payment = { id: string; amount: number; paid_at: string; correction_of_id: string | null; job: { job_code: string } | null; txn: { purpose: string | null } | null }

export const listHolders = () => ask<Holder[]>(supabase.rpc('float_summary'))
export const listEntries = () => ask<Entry[]>(supabase.from('float_transactions')
  .select('id, kind, amount, purpose, pay_mode, txn_date, received_at, not_received_at, no_bill_reason, job:jobs(job_code)')
  .order('created_at', { ascending: false }).limit(30))
export const listRequests = () => ask<FloatRequest[]>(supabase.from('float_requests')
  .select('id, amount, approved_amount, reason, status, created_at, job:jobs(job_code), account:float_accounts(supervisor_id), money:float_transactions(not_received_at, received_at)')
  .order('created_at', { ascending: false }).limit(50))
// approved, and not given yet (or given and said not to have arrived)
export const toBeGiven = (r: FloatRequest) => r.status === 'approved' && r.money.every((m) => m.not_received_at)

export const setLimit = (supervisorId: string, limit: number) => ask(supabase.rpc('set_float_limit', { p_supervisor: supervisorId, p_limit: limit }))
export const requestFloat = (amount: number, jobId: string | null, reason: string) =>
  ask(supabase.rpc('request_float', { p_amount: amount, p_job: jobId, p_reason: reason }))
export const decideFloat = (id: string, approve: boolean) => ask(supabase.rpc('decide_float_request', { p_id: id, p_approve: approve }))
export const giveFloat = (requestId: string, mode: PayMode, reference: string) =>
  ask(supabase.rpc('give_float', { p_request: requestId, p_pay_mode: mode, p_reference: reference }))
export const confirmFloat = (entryId: string, received: boolean) => ask(supabase.rpc('confirm_float', { p_txn: entryId, p_received: received }))
export const spendFloat = (jobId: string | null, purpose: string, amount: number, noBillReason: string, photo: Proof | null) =>
  ask(supabase.rpc('spend_float', { p_job: jobId, p_purpose: purpose, p_amount: amount, p_no_bill_reason: noBillReason, p_photo: photo && sentProof(photo) }))
export const returnFloat = (amount: number, photo: Proof) => ask(supabase.rpc('return_float', { p_amount: amount, p_photo: sentProof(photo) }))

export const listUnpaid = () => ask<UnpaidDay[]>(supabase.rpc('unpaid_labour'))
export const listPayments = () => ask<Payment[]>(supabase.from('outsourced_payments')
  .select('id, amount, paid_at, correction_of_id, job:jobs(job_code), txn:float_transactions(purpose)').order('paid_at', { ascending: false }).limit(30))
export const setWage = (dayId: string, amount: number) => ask(supabase.rpc('set_wage', { p_day: dayId, p_amount: amount }))
export const payOutsourced = (jobId: string, personId: string) => ask(supabase.rpc('pay_outsourced', { p_job: jobId, p_person: personId }))
export const undoPayment = (id: string, reason: string) => ask(supabase.rpc('undo_payment', { p_id: id, p_reason: reason }))
