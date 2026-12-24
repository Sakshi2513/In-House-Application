// Colours and the few building blocks every screen uses. Colours match the Figma screens.
import { useState, type ReactNode } from 'react'
import { ActivityIndicator, KeyboardAvoidingView, Pressable, ScrollView, StyleSheet, Text, TextInput, View, type TextInputProps } from 'react-native'
import { SafeAreaView } from 'react-native-safe-area-context'

export const colors = { ink: '#17202E', mute: '#5E6878', line: '#E2E6EC', page: '#F5F6F8', card: '#FFFFFF', gold: '#F5B82E', bad: '#B93227', badLight: '#FDEBE9' }

export function Screen({ title, subtitle, children }: { title: string; subtitle?: string; children: ReactNode }) {
  return (
    <SafeAreaView style={styles.screen}>
      <KeyboardAvoidingView style={styles.screen} behavior="padding">
        <ScrollView contentContainerStyle={styles.content} keyboardShouldPersistTaps="handled">
          <Text style={styles.title}>{title}</Text>
          {subtitle ? <Text style={styles.subtitle}>{subtitle}</Text> : null}
          {children}
        </ScrollView>
      </KeyboardAvoidingView>
    </SafeAreaView>
  )
}

export function Field({ label, ...input }: { label: string } & TextInputProps) {
  return (
    <View style={styles.field}>
      <Text style={styles.label}>{label}</Text>
      <TextInput style={styles.input} placeholderTextColor={colors.mute} autoCapitalize="none" autoCorrect={false} accessibilityLabel={label} {...input} />
    </View>
  )
}

export const ErrorNote = ({ message }: { message: string }) => (message ? <Text style={styles.error}>{message}</Text> : null)

export function Button({ label, onPress, busy }: { label: string; onPress: () => void; busy?: boolean }) {
  return (
    <Pressable style={({ pressed }) => [styles.button, (pressed || busy) && styles.dim]} onPress={onPress} disabled={busy} accessibilityRole="button">
      {busy ? <ActivityIndicator color={colors.ink} /> : <Text style={styles.buttonText}>{label}</Text>}
    </Pressable>
  )
}

// Runs one action at a time and keeps its error message.
export function useAction() {
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')
  async function run(action: () => Promise<unknown>) {
    setBusy(true)
    setError('')
    try {
      await action()
    } catch (e) {
      setError((e as Error).message)
    } finally {
      setBusy(false)
    }
  }
  return { busy, error, setError, run }
}

const styles = StyleSheet.create({
  screen: { flex: 1, backgroundColor: colors.page },
  content: { padding: 24, gap: 16 },
  title: { fontSize: 26, fontWeight: '700', color: colors.ink, marginTop: 24 },
  subtitle: { fontSize: 15, color: colors.mute, marginTop: -8 },
  field: { gap: 6 },
  label: { fontSize: 14, fontWeight: '600', color: colors.ink },
  input: { backgroundColor: colors.card, borderWidth: 1, borderColor: colors.line, borderRadius: 12, padding: 14, fontSize: 16, color: colors.ink },
  error: { backgroundColor: colors.badLight, color: colors.bad, borderRadius: 12, padding: 12, fontSize: 14 },
  button: { backgroundColor: colors.gold, borderRadius: 12, padding: 16, alignItems: 'center' },
  dim: { opacity: 0.6 },
  buttonText: { fontSize: 16, fontWeight: '700', color: colors.ink },
})
