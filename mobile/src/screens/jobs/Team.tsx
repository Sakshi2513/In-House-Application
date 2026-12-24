import { useEffect, useState } from 'react'
import { addToTeam, listTeam, removeFromTeam, type Member } from '../../jobs'
import { listPeople, type Person } from '../../people'
import type { ScreenProps } from '../../routes'
import { Button, Card, ErrorNote, Screen, useAction } from '../../ui'

export function Team({ route, myId }: ScreenProps<'Team'> & { myId: string }) {
  const { jobId } = route.params
  const [team, setTeam] = useState<Member[]>()
  // for a supervisor the access rules already limit this to the own team
  const [workers, setWorkers] = useState<Person[]>([])
  const { busy, error, run } = useAction()

  const load = async () => {
    const [t, people] = await Promise.all([listTeam(jobId), listPeople()])
    setTeam(t)
    setWorkers(people.filter((p) => p.role === 'worker'))
  }
  useEffect(() => { run(load) }, [jobId])

  const change = (action: () => Promise<unknown>) => run(async () => {
    await action()
    await load()
  })

  const free = workers.filter((w) => w.is_active && !team?.some((m) => m.worker_id === w.id))

  return (
    <Screen subtitle={team ? `${team.length} on this job` : 'Loading…'}>
      <ErrorNote message={error} />
      {team?.map((member) => (
        <Card key={member.id} title={workers.find((w) => w.id === member.worker_id)?.full_name ?? 'Another team’s worker'} lines={['On this job · tap to remove']}
          onPress={busy ? undefined : () => change(() => removeFromTeam(member.id, myId))} />
      ))}
      {team && free.length === 0 ? <Card title="No one left to add" lines={['Admin adds workers under People.']} /> : null}
      {team && free.map((w) => <Button key={w.id} label={`Add ${w.full_name}`} quiet busy={busy} onPress={() => change(() => addToTeam(jobId, w.id, myId))} />)}
    </Screen>
  )
}
