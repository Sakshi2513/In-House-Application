import { useFocusEffect } from '@react-navigation/native'
import { useCallback, useState } from 'react'
import { listJobs, statusNames, type Job } from '../../jobs'
import type { ScreenProps } from '../../routes'
import { Button, Card, ErrorNote, Screen, useAction } from '../../ui'

export function Jobs({ navigation, canCreate }: ScreenProps<'Jobs'> & { canCreate: boolean }) {
  const [jobs, setJobs] = useState<Job[]>()
  const { busy, error, run } = useAction()
  const load = () => run(async () => setJobs(await listJobs()))

  useFocusEffect(useCallback(() => { load() }, []))

  return (
    <Screen subtitle={jobs ? `${jobs.length} jobs` : 'Loading…'}>
      {canCreate ? <Button label="Create a job" onPress={() => navigation.navigate('NewJob')} /> : null}
      <ErrorNote message={error} />
      {error ? <Button label="Try again" onPress={load} busy={busy} quiet /> : null}
      {jobs?.map((job) => (
        <Card key={job.id} title={`${job.job_code} · ${job.site.name}`} onPress={() => navigation.navigate('Job', { id: job.id })}
          lines={[`${job.work_type.name} · ${statusNames[job.status]}`, job.supervisor?.full_name ?? 'No supervisor']} />
      ))}
    </Screen>
  )
}
