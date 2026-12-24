import { signOut, type Me } from '../account'
import { Button, Screen } from '../ui'

const roles = { worker: 'Site worker', supervisor: 'Supervisor', admin: 'Admin', accounts: 'Accounts' }

export function Home({ me, onDone }: { me: Me; onDone: () => Promise<unknown> }) {
  const today = new Date().toLocaleDateString('en-IN', { weekday: 'long', day: 'numeric', month: 'long' })
  const next = me.role === 'accounts' ? 'Accounts work is done on the computer, not in this app.' : `${roles[me.role]} screens are being built.`

  return (
    <Screen title={me.full_name} subtitle={`${roles[me.role]} · ${today}\n\n${next}`}>
      <Button label="Sign out" onPress={() => signOut().then(onDone)} />
    </Screen>
  )
}
