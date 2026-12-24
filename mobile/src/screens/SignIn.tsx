import { useState } from 'react'
import { signIn } from '../account'
import { Button, ErrorNote, Field, Screen, useAction } from '../ui'

export function SignIn({ onDone }: { onDone: () => Promise<unknown> }) {
  const [mobile, setMobile] = useState('')
  const [password, setPassword] = useState('')
  const { busy, error, run } = useAction()

  const submit = () => run(async () => {
    await signIn(mobile, password)
    await onDone()
  })

  return (
    <Screen title="Sign in" subtitle="Pune In-house">
      <Field label="Mobile number" value={mobile} onChangeText={setMobile} keyboardType="phone-pad" maxLength={15} placeholder="Enter mobile number" />
      <Field label="Password" value={password} onChangeText={setPassword} secureTextEntry onSubmitEditing={submit} placeholder="The first time, use the temporary one" />
      <ErrorNote message={error} />
      <Button label="Sign in" onPress={submit} busy={busy} />
    </Screen>
  )
}
