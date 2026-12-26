import { useEffect, useState } from 'react'
import { requestFloat } from '../../float'
import { listJobs, type Job } from '../../jobs'
import type { ScreenProps } from '../../routes'
import { Button, Choice, ErrorNote, Field, Screen, useAction } from '../../ui'

export function AskFloat({ navigation }: ScreenProps<'AskFloat'>) {
  const [jobs, setJobs] = useState<Job[]>([])
  const [amount, setAmount] = useState('')
  const [jobId, setJobId] = useState<string | null>(null)
  const [reason, setReason] = useState('')
  const { busy, error, setError, run } = useAction()

  useEffect(() => { run(async () => setJobs((await listJobs()).filter((j) => j.status === 'new' || j.status === 'running'))) }, [])

  const send = () => {
    if (!(Number(amount) > 0)) return setError('Enter the amount')
    if (!reason.trim()) return setError('Write why')
    run(async () => {
      await requestFloat(Number(amount), jobId, reason)
      navigation.goBack()
    })
  }

  return (
    <Screen subtitle="Admin approves it first.">
      <Field label="Amount (₹)" value={amount} onChangeText={setAmount} keyboardType="decimal-pad" />
      <Choice label="For which job (optional)" value={jobId} onChange={setJobId}
        options={jobs.map((j) => ({ value: j.id, label: `${j.job_code} ${j.site.name}` }))} />
      <Field label="Why" value={reason} onChangeText={setReason} autoCapitalize="sentences" />
      <ErrorNote message={error} />
      <Button label="Send request" busy={busy} onPress={send} />
    </Screen>
  )
}
