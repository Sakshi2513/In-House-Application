// Decides which screen to show from who is signed in.
import { NavigationContainer } from '@react-navigation/native'
import { createNativeStackNavigator } from '@react-navigation/native-stack'
import { StatusBar } from 'expo-status-bar'
import { useCallback, useEffect, useState } from 'react'
import { SafeAreaProvider } from 'react-native-safe-area-context'
import { loadMe, type Me } from './src/account'
import type { Routes } from './src/routes'
import { AddClient } from './src/screens/admin/AddClient'
import { DayReview } from './src/screens/approve/DayReview'
import { Days } from './src/screens/approve/Days'
import { JoinRequests } from './src/screens/approve/JoinRequests'
import { TeamLeave } from './src/screens/approve/TeamLeave'
import { Holidays } from './src/screens/admin/Holidays'
import { PersonLeave } from './src/screens/admin/PersonLeave'
import { AddPerson } from './src/screens/admin/AddPerson'
import { NewJob } from './src/screens/admin/NewJob'
import { People } from './src/screens/admin/People'
import { Person } from './src/screens/admin/Person'
import { Requests } from './src/screens/admin/Requests'
import { Stock } from './src/screens/admin/Stock'
import { Vehicles } from './src/screens/admin/Vehicles'
import { WorkTypes } from './src/screens/admin/WorkTypes'
import { AskFloat } from './src/screens/float/AskFloat'
import { Float } from './src/screens/float/Float'
import { OfficeFloat } from './src/screens/float/OfficeFloat'
import { PayLabour } from './src/screens/float/PayLabour'
import { ReturnFloat } from './src/screens/float/ReturnFloat'
import { SpendFloat } from './src/screens/float/SpendFloat'
import { Home } from './src/screens/Home'
import { Job } from './src/screens/jobs/Job'
import { Jobs } from './src/screens/jobs/Jobs'
import { Team } from './src/screens/jobs/Team'
import { Journeys } from './src/screens/journeys/Journeys'
import { Review } from './src/screens/journeys/Review'
import { Buy } from './src/screens/purchases/Buy'
import { Confirm } from './src/screens/purchases/Confirm'
import { StartJourney } from './src/screens/journeys/StartJourney'
import { Attendance } from './src/screens/me/Attendance'
import { Leave } from './src/screens/me/Leave'
import { Me as MyDetails } from './src/screens/me/Me'
import { SetPassword } from './src/screens/SetPassword'
import { JobDetails } from './src/screens/site/JobDetails'
import { Labour } from './src/screens/site/Labour'
import { SignIn } from './src/screens/SignIn'
import { Material } from './src/screens/site/Material'
import { OtherJob } from './src/screens/site/OtherJob'
import { Problem } from './src/screens/site/Problem'
import { WorkDone } from './src/screens/site/WorkDone'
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
              {({ navigation }) => <Home me={me} onDone={refresh} open={(screen) => navigation.navigate(screen)} />}
            </Stack.Screen>
            <Stack.Screen name="Me">{(props) => <MyDetails {...props} me={me} />}</Stack.Screen>
            <Stack.Screen name="ChangePassword" options={{ headerShown: false }}>
              {({ navigation }) => <SetPassword mobile={me.mobile_number} onCancel={navigation.goBack} onDone={async () => { await refresh(); navigation.goBack() }} />}
            </Stack.Screen>
            {me.role === 'worker' || me.role === 'supervisor' ? (
              <>
                <Stack.Screen name="Journeys">{(props) => <Journeys {...props} myId={me.id} />}</Stack.Screen>
                <Stack.Screen name="StartJourney" options={{ title: 'Start a journey' }}>{(props) => <StartJourney {...props} myId={me.id} />}</Stack.Screen>
                <Stack.Screen name="Leave" options={{ title: 'Leave' }}>{() => <Leave myId={me.id} />}</Stack.Screen>
                <Stack.Screen name="Attendance" options={{ title: 'My attendance' }}>{() => <Attendance myId={me.id} />}</Stack.Screen>
                <Stack.Screen name="JobDetails" component={JobDetails} options={{ title: 'Job details' }} />
                <Stack.Screen name="Labour" component={Labour} options={{ title: 'Outsourced labour' }} />
                <Stack.Screen name="Buy" options={{ title: 'Buy on site' }}>{(props) => <Buy {...props} myId={me.id} />}</Stack.Screen>
                <Stack.Screen name="OtherJob" component={OtherJob} options={{ title: 'Work at another job' }} />
                <Stack.Screen name="Material" options={{ title: 'Material from godown' }}>{(props) => <Material {...props} myId={me.id} />}</Stack.Screen>
                <Stack.Screen name="WorkDone" options={{ title: 'Work done' }}>{(props) => <WorkDone {...props} myId={me.id} />}</Stack.Screen>
                <Stack.Screen name="Problem" options={{ title: 'Report a problem' }}>{(props) => <Problem {...props} myId={me.id} />}</Stack.Screen>
              </>
            ) : null}
            {me.role === 'admin' || me.role === 'supervisor' ? (
              <>
                <Stack.Screen name="Jobs">{(props) => <Jobs {...props} canCreate={me.role === 'admin'} />}</Stack.Screen>
                <Stack.Screen name="Job">{(props) => <Job {...props} myId={me.id} isAdmin={me.role === 'admin'} />}</Stack.Screen>
                <Stack.Screen name="Team">{(props) => <Team {...props} myId={me.id} />}</Stack.Screen>
                <Stack.Screen name="Days" options={{ title: 'Days to approve' }}>{(props) => <Days {...props} myId={me.id} />}</Stack.Screen>
                <Stack.Screen name="DayReview" component={DayReview} options={{ title: 'One day' }} />
                <Stack.Screen name="TeamLeave" options={{ title: 'Leave and day types' }}>{() => <TeamLeave myId={me.id} isAdmin={me.role === 'admin'} />}</Stack.Screen>
                <Stack.Screen name="JoinRequests" component={JoinRequests} options={{ title: 'Requests to join a job' }} />
                <Stack.Screen name="Float" component={Float} options={{ title: 'Money I hold' }} />
                <Stack.Screen name="AskFloat" component={AskFloat} options={{ title: 'Ask for float' }} />
                <Stack.Screen name="SpendFloat" options={{ title: 'Spent from the float' }}>{(props) => <SpendFloat {...props} myId={me.id} />}</Stack.Screen>
                <Stack.Screen name="ReturnFloat" options={{ title: 'Return money' }}>{(props) => <ReturnFloat {...props} myId={me.id} />}</Stack.Screen>
                <Stack.Screen name="PayLabour" component={PayLabour} options={{ title: 'Pay outsourced labour' }} />
                <Stack.Screen name="OfficeFloat" component={OfficeFloat} options={{ title: 'Supervisor float' }} />
                <Stack.Screen name="Holidays" options={{ title: 'Holidays and leave' }}>{(props) => <Holidays {...props} myId={me.id} />}</Stack.Screen>
                <Stack.Screen name="PersonLeave" component={PersonLeave} options={{ title: 'Leave and weekly off' }} />
                <Stack.Screen name="Confirm" options={{ title: 'Purchases to confirm' }}>{() => <Confirm myId={me.id} isAdmin={me.role === 'admin'} />}</Stack.Screen>
                <Stack.Screen name="Review" options={{ title: 'Journeys to approve' }}>{() => <Review myId={me.id} isAdmin={me.role === 'admin'} />}</Stack.Screen>
              </>
            ) : null}
            {me.role === 'admin' ? (
              <>
                <Stack.Screen name="People" component={People} />
                <Stack.Screen name="AddPerson" component={AddPerson} options={{ title: 'Add a person' }} />
                <Stack.Screen name="Person" component={Person} />
                <Stack.Screen name="NewJob" component={NewJob} options={{ title: 'Create a job' }} />
                <Stack.Screen name="AddClient" component={AddClient} options={{ title: 'Client and site' }} />
                <Stack.Screen name="Requests" component={Requests} options={{ title: 'Extra work and handovers' }} />
                <Stack.Screen name="Stock" component={Stock} options={{ title: 'Godown stock' }} />
                <Stack.Screen name="Vehicles" component={Vehicles} options={{ title: 'Company vehicles' }} />
                <Stack.Screen name="WorkTypes" component={WorkTypes} options={{ title: 'Work types' }} />
              </>
            ) : null}
          </Stack.Navigator>
        </NavigationContainer>
      )}
    </SafeAreaProvider>
  )
}
