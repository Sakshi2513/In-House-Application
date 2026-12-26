import { useEffect, useState } from 'react'
import { Alert } from 'react-native'
import { loadJob, rupees, statusNames, type Job as JobRecord } from '../../jobs'
import type { ScreenProps } from '../../routes'
import { Button, Card, ErrorNote, Screen, useAction } from '../../ui'
import { setSiteLocation } from '../../visits'
import { JobActions } from './JobActions'
import { SiteRecords } from './SiteRecords'

export function Job({ route, navigation, myId, isAdmin }: ScreenProps<'Job'> & { myId: string; isAdmin: boolean }) {
  const [job, setJob] = useState<JobRecord>()
  const { busy, error, run } = useAction()
  const load = () => run(async () => setJob(await loadJob(route.params.id)))

  useEffect(() => { load() }, [route.params.id])

  const setLocation = () => Alert.alert('Set site location', 'Do this only while you are standing at the site.', [
    { text: 'Cancel', style: 'cancel' },
    { text: 'I am at the site', onPress: () => run(async () => {
      await setSiteLocation(route.params.id)
      setJob(await loadJob(route.params.id))
    }) },
  ])

  return (
    <Screen subtitle={job || error ? undefined : 'Loading…'}>
      <ErrorNote message={error} />
      {error ? <Button label="Try again" onPress={load} busy={busy} quiet /> : null}
      {job ? (
        <Card title={`${job.job_code} · ${job.site.name}`} lines={[
          `Client: ${job.client?.name ?? 'Not shown'}`,
          `Address: ${job.site.address}`,
          `Map location: ${job.site.location ? 'Set' : 'Not set'}`,
          `Work: ${job.work_type.name}`,
          `Sales Order No.: ${job.sales_order_no ?? 'None'}`,
          `Supervisor: ${job.supervisor?.full_name ?? 'None'}`,
          `Status: ${statusNames[job.status]}`,
          `Job value: ${job.job_value === null ? 'Not set' : rupees(job.job_value)}`,
          job.source === 'admin' ? 'Created by Admin' : 'From the inspection app',
        ]} />
      ) : null}
      {job ? (
        <>
          <Button label="Team on this job" onPress={() => navigation.navigate('Team', { jobId: job.id })} />
          <Button label={job.site.location ? 'Set site location again' : 'Set site location'} quiet busy={busy} onPress={setLocation} />
          <JobActions job={job} myId={myId} isAdmin={isAdmin} onChanged={load} />
          <SiteRecords jobId={job.id} />
        </>
      ) : null}
    </Screen>
  )
}
