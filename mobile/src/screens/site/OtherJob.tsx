import { useEffect, useState } from 'react'
import { Text } from 'react-native'
import { date, time } from '../../dates'
import { askJob, listMyRequests, listOtherJobs, requestStatusNames, type MyRequest, type OtherJob as Job } from '../../jobRequests'
import { Button, Card, Choice, colors, ErrorNote, Field, Screen, useAction } from '../../ui'

export function OtherJob() {
  const [jobs, setJobs] = useState<Job[]>()
  const [requests, setRequests] = useState<MyRequest[]>([])
  const [jobId, setJobId] = useState<string | null>(null)
  const [reason, setReason] = useState('')
  const { busy, error, setError, run } = useAction()

  const load = async () => {
    const [j, r] = await Promise.all([listOtherJobs(), listMyRequests()])
    setJobs(j)
    setRequests(r)
  }
  useEffect(() => { run(load) }, [])

  const send = () => {
    if (!jobId) return setError('Choose the job')
    if (!reason.trim()) return setError('Write the reason')
    run(async () => {
      await askJob(jobId, reason)
      setJobId(null)
      setReason('')
      await load()
    })
  }

  return (
    <Screen subtitle={jobs ? 'That job’s supervisor decides.' : 'Loading…'}>
      <Choice label="Job" value={jobId} onChange={setJobId} options={(jobs ?? []).map((j) => ({ value: j.id, label: `${j.job_code} ${j.site} · ${j.work_type}` }))} />
      {jobs?.length === 0 ? <Text style={{ color: colors.mute }}>There is no other open job.</Text> : null}
      <Field label="Reason" value={reason} onChangeText={setReason} autoCapitalize="sentences" />
      <ErrorNote message={error} />
      <Button label="Ask to work there" busy={busy} onPress={send} />
      <Button label="Refresh" quiet busy={busy} onPress={() => run(load)} />
      {requests.map((r) => (
        <Card key={r.id} title={`${r.job_code} · ${r.site}`} lines={[
          `${requestStatusNames[r.status]} · asked ${date(r.created_at)} ${time(r.created_at)}`, r.reject_reason ?? '',
        ].filter(Boolean)} />
      ))}
    </Screen>
  )
}
