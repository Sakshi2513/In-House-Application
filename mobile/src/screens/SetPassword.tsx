import { useState } from 'react'
import { changePassword } from '../account'
import { Button, ErrorNote, Field, Screen, useAction } from '../ui'

export function SetPassword({ mobile, onDone }: { mobile: string; onDone: () => Promise<unknown> }) {
  const [password, setPassword] = useState('')
  const [again, setAgain] = useState('')
  const { busy, error, setError, run } = useAction()

  function submit() {
    if (password.length < 8) return setError('Use at least 8 characters')
    if (password !== again) return setError('The two passwords do not match')
    run(async () => {
      await changePassword(mobile, password)
      await onDone()
    })
  }

  return (
    <Screen title="Set your password" subtitle="The office can reset it but cannot see it.">
      <Field label="New password" value={password} onChangeText={setPassword} secureTextEntry placeholder="At least 8 characters" />
      <Field label="New password again" value={again} onChangeText={setAgain} secureTextEntry onSubmitEditing={submit} placeholder="Type it once more" />
      <ErrorNote message={error} />
      <Button label="Save password" onPress={submit} busy={busy} />
    </Screen>
  )
}
