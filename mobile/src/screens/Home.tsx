import { Text } from 'react-native'
import { roleNames, signOut, type Me } from '../account'
import { Button, colors, Screen } from '../ui'
import { Today } from './Today'

export function Home({ me, onDone, open }: { me: Me; onDone: () => Promise<unknown>; open: (screen: 'People' | 'Jobs' | 'WorkTypes' | 'Journeys' | 'Review' | 'Vehicles' | 'Stock' | 'Confirm' | 'Me' | 'Days' | 'Requests' | 'TeamLeave' | 'JoinRequests' | 'Float' | 'PayLabour' | 'OfficeFloat' | 'Holidays') => void }) {
  const today = new Date().toLocaleDateString('en-IN', { weekday: 'long', day: 'numeric', month: 'long' })
  const marksDay = me.role === 'worker' || me.role === 'supervisor'
  const next = {
    admin: 'More Admin screens are being built.',
    supervisor: 'More supervisor screens are being built.',
    worker: 'More site worker screens are being built.',
    accounts: 'Accounts work is done on the computer, not in this app.',
  }[me.role]

  return (
    <Screen title={me.full_name} subtitle={`${roleNames[me.role]} · ${today}`}>
      {marksDay ? <Today userId={me.id} isWorker={me.role === 'worker'} /> : null}
      {marksDay ? <Button label="My journeys" quiet onPress={() => open('Journeys')} /> : null}
      {me.role === 'supervisor' || me.role === 'admin' ? <Button label="Days to approve" quiet onPress={() => open('Days')} /> : null}
      {me.role === 'supervisor' || me.role === 'admin' ? <Button label="Leave and day types" quiet onPress={() => open('TeamLeave')} /> : null}
      {me.role === 'supervisor' || me.role === 'admin' ? <Button label="Requests to join a job" quiet onPress={() => open('JoinRequests')} /> : null}
      {me.role === 'supervisor' || me.role === 'admin' ? <Button label="Journeys to approve" quiet onPress={() => open('Review')} /> : null}
      {me.role === 'supervisor' || me.role === 'admin' ? <Button label="Purchases to confirm" quiet onPress={() => open('Confirm')} /> : null}
      {me.role === 'supervisor' ? <Button label="Money I hold" quiet onPress={() => open('Float')} /> : null}
      {me.role === 'supervisor' ? <Button label="Pay outsourced labour" quiet onPress={() => open('PayLabour')} /> : null}
      {me.role === 'supervisor' ? <Button label="My jobs and teams" quiet onPress={() => open('Jobs')} /> : null}
      {me.role === 'admin' ? (
        <>
          <Button label="People" onPress={() => open('People')} />
          <Button label="Jobs" onPress={() => open('Jobs')} />
          <Button label="Extra work and handovers" quiet onPress={() => open('Requests')} />
          <Button label="Supervisor float" quiet onPress={() => open('OfficeFloat')} />
          <Button label="Holidays and leave" quiet onPress={() => open('Holidays')} />
          <Button label="Godown stock" quiet onPress={() => open('Stock')} />
          <Button label="Work types" quiet onPress={() => open('WorkTypes')} />
          <Button label="Company vehicles" quiet onPress={() => open('Vehicles')} />
        </>
      ) : null}
      <Button label="Me" quiet onPress={() => open('Me')} />
      <Button label="Sign out" quiet onPress={() => signOut().then(onDone)} />
      <Text style={{ color: colors.mute }}>{next}</Text>
    </Screen>
  )
}
