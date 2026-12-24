// The screens reached from Home, and what each one is given.
import type { NativeStackScreenProps } from '@react-navigation/native-stack'

export type Routes = {
  Home: undefined
  People: undefined
  AddPerson: undefined
  Person: { id: string }
}

export type ScreenProps<Name extends keyof Routes> = NativeStackScreenProps<Routes, Name>
