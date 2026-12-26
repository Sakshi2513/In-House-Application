// What can be done with a job: finish, hold, re-open, extra work and handover.
import { useEffect, useState } from 'react'
import { Alert, Image, Linking } from 'react-native'
import { addExtra, askHandover, extraStatusNames, handoverWaiting, listExtras, listSupervisors, reopenJob, reopenNames, setJobStatus, type Extra, type ReopenWhy } from '../../jobActions'
import { rupees, type Job } from '../../jobs'
import { PermissionOff } from '../../place'
import { takeProof, type Proof } from '../../proof'
import { Button, Card, Choice, ErrorNote, Field, useAction } from '../../ui'

type Props = { job: Job; myId: string; isAdmin: boolean; onChanged: () => void }
// the form that is open
type Form = 'hold' | 'cancel' | 'finish' | 'reopen' | 'extra' | 'handover'

export function JobActions({ job, myId, isAdmin, onChanged }: Props) {
  const [form, setForm] = useState<Form>()
  const [text, setText] = useState('')
  const [amount, setAmount] = useState('')
  const [why, setWhy] = useState<ReopenWhy | null>(null)
  const [to, setTo] = useState<string | null>(null)
  const [supervisors, setSupervisors] = useState<{ id: string; full_name: string }[]>([])
  const [photo, setPhoto] = useState<Proof | null>(null)
  const [extras, setExtras] = useState<Extra[]>([])
  const [waiting, setWaiting] = useState(false)
  const [permissionOff, setPermissionOff] = useState(false)
  const { busy, error, setError, run } = useAction()

  const load = async () => {
    const [e, w, s] = await Promise.all([listExtras(job.id), handoverWaiting(job.id), listSupervisors()])
    setExtras(e)
    setWaiting(w)
    setSupervisors(s)
  }
  useEffect(() => { run(load) }, [job.id])

  const open = (next: Form) => {
    setForm(next)
    setText('')
    setAmount('')
    setWhy(null)
    setTo(null)
    setPhoto(null)
    setError('')
  }

  const done = (action: () => Promise<unknown>) => run(async () => {
    await action()
    setForm(undefined)
    await load()
    onChanged()
  })

  const addPhoto = () => run(async () => {
    setPermissionOff(false)
    try {
      const taken = await takeProof(myId, 'back')
      if (taken) setPhoto(taken)
    } catch (e) {
      setPermissionOff(e instanceof PermissionOff)
      throw e
    }
  })

  const resume = () => Alert.alert('Resume this job', 'Work can start again.', [
    { text: 'Cancel', style: 'cancel' },
    { text: 'Resume', onPress: () => done(() => setJobStatus(job.id, 'running', '')) },
  ])

  const save = () => {
    const value = Number(amount.replace(',', '.'))
    if (form === 'finish') return done(() => setJobStatus(job.id, 'finished', text))
    if (!text.trim()) return setError('Write the reason')
    if (form === 'hold') return done(() => setJobStatus(job.id, 'on_hold', text))
    if (form === 'cancel') return done(() => setJobStatus(job.id, 'cancelled', text))
    if (form === 'reopen') return why ? done(() => reopenJob(job.id, why, text)) : setError('Choose why')
    if (form === 'handover') return to ? done(() => askHandover(job.id, to, text)) : setError('Choose the new supervisor')
    if (!(value > 0)) return setError('Enter the estimated amount')
    done(() => addExtra(job.id, text, value, photo))
  }

  const working = job.status === 'new' || job.status === 'running'
  const titles: Record<Form, string> = { hold: 'Put on hold', cancel: 'Cancel the job', finish: 'Mark finished', reopen: 'Re-open', extra: 'Send to Admin', handover: 'Send to Admin' }

  return (
    <>
      {extras.map((e) => (
        <Card key={e.id} title={`Extra work: ${e.description}`} lines={[`${rupees(e.amount)} · ${extraStatusNames[e.status]}`, e.decision_note ?? ''].filter(Boolean)} />
      ))}
      {waiting ? <Card title="Handover" lines={['Waiting for Admin to confirm']} /> : null}
      {form ? (
        <>
          {form === 'reopen' ? <Choice label="Why?" options={Object.entries(reopenNames).map(([value, label]) => ({ value: value as ReopenWhy, label }))} value={why} onChange={setWhy} /> : null}
          {form === 'handover' ? <Choice label="New supervisor" options={supervisors.filter((s) => s.id !== myId).map((s) => ({ value: s.id, label: s.full_name }))} value={to} onChange={setTo} /> : null}
          <Field label={form === 'extra' ? 'What was found' : form === 'reopen' ? 'What needs doing again' : form === 'finish' ? 'Final note (optional)' : 'Reason'}
            value={text} onChangeText={setText} autoCapitalize="sentences" />
          {form === 'extra' ? (
            <>
              <Field label="Estimated extra (₹)" value={amount} onChangeText={setAmount} keyboardType="decimal-pad" />
              {photo ? <Image source={{ uri: photo.uri }} style={{ width: 96, height: 96, borderRadius: 10 }} /> : null}
              <Button label={photo ? 'Take the photo again' : 'Add a photo (optional)'} quiet busy={busy} onPress={addPhoto} />
            </>
          ) : null}
          <ErrorNote message={error} />
          {permissionOff ? <Button label="Open phone settings" quiet onPress={() => Linking.openSettings()} /> : null}
          <Button label={titles[form]} busy={busy} onPress={save} />
          <Button label="Back" quiet onPress={() => setForm(undefined)} />
        </>
      ) : (
        <>
          <ErrorNote message={error} />
          {working ? <Button label="Mark finished" quiet onPress={() => open('finish')} /> : null}
          {working && !isAdmin ? <Button label="Extra work found" quiet onPress={() => open('extra')} /> : null}
          {working ? <Button label="Put on hold" quiet onPress={() => open('hold')} /> : null}
          {job.status === 'on_hold' ? <Button label="Resume the job" quiet busy={busy} onPress={resume} /> : null}
          {job.status === 'finished' ? <Button label="Re-open this job" quiet onPress={() => open('reopen')} /> : null}
          {!isAdmin && !waiting && (working || job.status === 'on_hold') ? <Button label="Hand over this job" quiet onPress={() => open('handover')} /> : null}
          {isAdmin && (working || job.status === 'on_hold') ? <Button label="Cancel the job" quiet onPress={() => open('cancel')} /> : null}
        </>
      )}
    </>
  )
}
