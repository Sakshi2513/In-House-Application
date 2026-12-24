import { Text } from 'react-native'
import { roleNames, signOut, type Me } from '../account'
import { Button, colors, Screen } from '../ui'

export function Home({ me, onDone, openPeople }: { me: Me; onDone: () => Promise<unknown>; openPeople: () => void }) {
  const today = new Date().toLocaleDateString('en-IN', { weekday: 'long', day: 'numeric', month: 'long' })
  const next = {
    admin: 'More Admin screens are being built.',
    supervisor: 'Supervisor screens are being built.',
    worker: 'Site worker screens are being built.',
    accounts: 'Accounts work is done on the computer, not in this app.',
  }[me.role]

  return (
    <Screen title={me.full_name} subtitle={`${roleNames[me.role]} · ${today}`}>
      {me.role === 'admin' ? <Button label="People" onPress={openPeople} /> : null}
      <Button label="Sign out" quiet onPress={() => signOut().then(onDone)} />
      <Text style={{ color: colors.mute }}>{next}</Text>
    </Screen>
  )
}
