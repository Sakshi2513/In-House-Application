// Decides which screen to show from who is signed in.
import { NavigationContainer } from '@react-navigation/native'
import { createNativeStackNavigator } from '@react-navigation/native-stack'
import { StatusBar } from 'expo-status-bar'
import { useCallback, useEffect, useState } from 'react'
import { SafeAreaProvider } from 'react-native-safe-area-context'
import { loadMe, type Me } from './src/account'
import type { Routes } from './src/routes'
import { AddPerson } from './src/screens/admin/AddPerson'
import { People } from './src/screens/admin/People'
import { Person } from './src/screens/admin/Person'
import { Home } from './src/screens/Home'
import { SetPassword } from './src/screens/SetPassword'
import { SignIn } from './src/screens/SignIn'
import { Button, ErrorNote, Screen, useAction } from './src/ui'

const Stack = createNativeStackNavigator<Routes>()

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
        <NavigationContainer>
          <Stack.Navigator>
            <Stack.Screen name="Home" options={{ headerShown: false }}>
              {({ navigation }) => <Home me={me} onDone={refresh} openPeople={() => navigation.navigate('People')} />}
            </Stack.Screen>
            {me.role === 'admin' ? (
              <>
                <Stack.Screen name="People" component={People} />
                <Stack.Screen name="AddPerson" component={AddPerson} options={{ title: 'Add a person' }} />
                <Stack.Screen name="Person" component={Person} />
              </>
            ) : null}
          </Stack.Navigator>
        </NavigationContainer>
      )}
    </SafeAreaProvider>
  )
}
