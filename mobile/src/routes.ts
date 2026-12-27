// The screens reached from Home, and what each one is given.
import type { NativeStackScreenProps } from '@react-navigation/native-stack'

export type Routes = {
  Home: undefined
  People: undefined
  AddPerson: undefined
  Person: { id: string }
  Jobs: undefined
  Job: { id: string }
  Team: { jobId: string }
  Journeys: undefined
  StartJourney: undefined
  Review: undefined
  Vehicles: undefined
  Stock: undefined
  WorkDone: { visitId: string; workType: string }
  Problem: { visitId: string }
  Material: { visitId: string; jobId: string }
  Buy: { visitId: string }
  Confirm: undefined
  Holidays: undefined
  PersonLeave: { id: string; name: string }
  Float: undefined
  AskFloat: undefined
  SpendFloat: undefined
  ReturnFloat: undefined
  PayLabour: undefined
  OfficeFloat: undefined
  OtherJob: undefined
  JoinRequests: undefined
  Leave: undefined
  TeamLeave: undefined
  Requests: undefined
  Days: undefined
  DayReview: { id: string }
  Me: undefined
  Attendance: undefined
  ChangePassword: undefined
  JobDetails: { jobId: string }
  Labour: { visitId: string }
  NewJob: undefined
  AddClient: { clientId: string; clientName: string } | undefined
  WorkTypes: undefined
}

export type ScreenProps<Name extends keyof Routes> = NativeStackScreenProps<Routes, Name>
