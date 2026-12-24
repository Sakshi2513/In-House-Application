// Decides which screen to show from who is signed in.
import { StatusBar } from 'expo-status-bar'
import { useCallback, useEffect, useState } from 'react'
import { SafeAreaProvider } from 'react-native-safe-area-context'
import { loadMe, type Me } from './src/account'
import { Home } from './src/screens/Home'
import { SetPassword } from './src/screens/SetPassword'
import { SignIn } from './src/screens/SignIn'
import { Button, ErrorNote, Screen, useAction } from './src/ui'

export default function App() {
  // undefined while loading, null when signed out
  const [me, setMe] = useState<Me | null>()
  const { busy, error, run } = useAction()
  const refresh = useCallback(async () => setMe(await loadMe()), [])

  useEffect(() => {
    run(refresh)
  }, [refresh])

  return (
    <SafeAreaProvider>
      <StatusBar style="dark" />
      {me === undefined ? (
        <Screen title="Pune In-house">
          <ErrorNote message={error} />
          <Button label="Try again" onPress={() => run(refresh)} busy={busy} />
        </Screen>
      ) : me === null ? (
        <SignIn onDone={refresh} />
      ) : me.must_change_password ? (
        <SetPassword mobile={me.mobile_number} onDone={refresh} />
      ) : (
        <Home me={me} onDone={refresh} />
      )}
    </SafeAreaProvider>
  )
}
