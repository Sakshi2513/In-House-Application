// Today's sites under the day card: arrive and leave.
import { useFocusEffect, useNavigation } from '@react-navigation/native'
import type { NativeStackNavigationProp } from '@react-navigation/native-stack'
import { useCallback, useState } from 'react'
import { Alert, Text, View } from 'react-native'
import type { Routes } from '../routes'
import { Button, Card, colors, ErrorNote, Field, useAction } from '../ui'
import { arrive, leaveSite, listSites, listVisits, type Site, type Visit } from '../visits'

const time = (iso: string) => new Date(iso).toLocaleTimeString('en-IN', { hour: 'numeric', minute: '2-digit' })

export function Sites({ userId, working, isWorker }: { userId: string; working: boolean; isWorker: boolean }) {
  const [sites, setSites] = useState<Site[]>()
  const [visits, setVisits] = useState<Visit[]>([])
  // set while the reason for arriving far away is being asked
  const [far, setFar] = useState<{ jobId: string; metres: number }>()
  const [reason, setReason] = useState('')
  const { busy, error, setError, run } = useAction()
  const navigation = useNavigation<NativeStackNavigationProp<Routes>>()

  const load = async () => {
    const [s, v] = await Promise.all([listSites(), listVisits(userId)])
    setSites(s)
    setVisits(v)
  }
  useFocusEffect(useCallback(() => { run(load) }, [userId, working]))

  const open = visits.find((v) => !v.left_at)

  const reach = (jobId: string, why: string) => run(async () => {
    const metres = await arrive(jobId, why)
    if (metres !== null) return setFar({ jobId, metres })
    setFar(undefined)
    setReason('')
    await load()
  })

  const askLeave = (visitId: string) => {
    const leave = (finished: boolean) => run(async () => { await leaveSite(visitId, finished); await load() })
    Alert.alert('Leave this site', 'Is the work here finished?', [
      { text: 'Cancel', style: 'cancel' },
      { text: 'Continues later', onPress: () => leave(false) },
      { text: 'Finished', onPress: () => leave(true) },
    ])
  }

  const times = (jobId: string) => visits.filter((v) => v.job_id === jobId)
    .map((v) => `Arrived ${time(v.arrived_at)}${v.left_at ? ` · left ${time(v.left_at)}` : ''}${v.is_far ? ' · far from site' : ''}`)

  return (
    <View style={{ gap: 12 }}>
      <Text style={{ color: colors.ink, fontWeight: '700', fontSize: 16 }}>Today’s sites</Text>
      {sites?.length === 0 ? <Text style={{ color: colors.mute }}>No job is given to you yet.</Text> : null}
      <ErrorNote message={error} />
      {sites?.map((job) => (
        <View key={job.id} style={{ gap: 8 }}>
          <Card title={`${job.job_code} · ${job.site.name}`} lines={[job.work_type.name, job.site.address, ...times(job.id), 'Tap for job details']}
            onPress={() => navigation.navigate('JobDetails', { jobId: job.id })} />
          {!working ? null : open?.job_id === job.id ? (
            <>
              <Text style={{ color: colors.mute }}>Saved here: {open.work_logs.length} work entries, {open.problems.length} problems</Text>
              <Button label="Add work done" busy={busy} onPress={() => navigation.navigate('WorkDone', { visitId: open.id, workType: job.work_type.name })} />
              <Button label="Material from godown" quiet onPress={() => navigation.navigate('Material', { visitId: open.id, jobId: job.id })} />
              <Button label="Buy on site" quiet onPress={() => navigation.navigate('Buy', { visitId: open.id })} />
              <Button label="Outsourced labour" quiet onPress={() => navigation.navigate('Labour', { visitId: open.id })} />
              <Button label="Report a problem" quiet onPress={() => navigation.navigate('Problem', { visitId: open.id })} />
              <Button label="Leave this site" quiet busy={busy} onPress={() => askLeave(open.id)} />
            </>
          ) : open ? null : far?.jobId === job.id ? (
            <>
              <ErrorNote message={`You are ${far.metres >= 1000 ? `${(far.metres / 1000).toFixed(1)} km` : `${far.metres} m`} from the site. Your supervisor will see this.`} />
              <Field label="Reason" value={reason} onChangeText={setReason} autoCapitalize="sentences" placeholder="For example, collecting material first" />
              <Button label="Save arrival" busy={busy} onPress={() => (reason.trim() ? reach(job.id, reason) : setError('Write the reason'))} />
              <Button label="Cancel" quiet onPress={() => setFar(undefined)} />
            </>
          ) : (
            <Button label="I have arrived" quiet busy={busy} onPress={() => reach(job.id, '')} />
          )}
        </View>
      ))}
      {isWorker ? <Button label="Work at another job" quiet onPress={() => navigation.navigate('OtherJob')} /> : null}
      <Button label="Refresh sites" quiet busy={busy} onPress={() => run(load)} />
    </View>
  )
}
