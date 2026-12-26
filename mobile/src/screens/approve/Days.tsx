import { useFocusEffect } from '@react-navigation/native'
import { useCallback, useState } from 'react'
import { Text, View } from 'react-native'
import { confirmVisit, decisionNames, listTeamDays, listVisitsToConfirm, type TeamDay, type VisitToConfirm } from '../../days'
import type { ScreenProps } from '../../routes'
import { date, time } from '../../dates'
import { Button, Card, Choice, colors, ErrorNote, Screen, useAction } from '../../ui'

const lines = (d: TeamDay) => [
  date(d.work_date),
  d.status === 'working' ? 'Not ended' : `${d.hours_worked} hours · ${decisionNames[d.approval_status]}`,
  d.is_flagged ? 'Check: fake location was on' : '',
  d.auto_closed_at ? 'Closed by the supervisor' : '',
].filter(Boolean)

export function Days({ navigation, myId }: ScreenProps<'Days'> & { myId: string }) {
  const [show, setShow] = useState<'waiting' | 'approved'>('waiting')
  const [days, setDays] = useState<TeamDay[]>()
  const [visits, setVisits] = useState<VisitToConfirm[]>([])
  const { busy, error, run } = useAction()

  const load = async () => {
    const [d, v] = await Promise.all([listTeamDays(myId, show === 'approved'), listVisitsToConfirm()])
    setDays(d)
    setVisits(v)
  }
  useFocusEffect(useCallback(() => { run(load) }, [myId, show]))

  return (
    <Screen subtitle={days ? `${days.length} days` : 'Loading…'}>
      <Choice label="Show" options={[{ value: 'waiting', label: 'Waiting' }, { value: 'approved', label: 'Approved' }]} value={show} onChange={setShow} />
      <ErrorNote message={error} />
      {days?.map((d) => <Card key={d.id} title={d.user?.full_name ?? 'Team member'} lines={lines(d)} onPress={() => navigation.navigate('DayReview', { id: d.id })} />)}
      {visits.length ? <Text style={{ color: colors.ink, fontWeight: '700', fontSize: 16 }}>Time at your jobs to confirm</Text> : null}
      {visits.map((v) => (
        <View key={v.id} style={{ gap: 8 }}>
          <Card title={`${v.full_name} · ${v.job_code}`} lines={[`${date(v.arrived_at)} · ${time(v.arrived_at)} to ${time(v.left_at)}`, v.is_far ? 'Arrived far from the site' : ''].filter(Boolean)} />
          <Button label="Confirm" quiet busy={busy} onPress={() => run(async () => { await confirmVisit(v.id); await load() })} />
        </View>
      ))}
    </Screen>
  )
}
