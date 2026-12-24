// Colours and the few building blocks every screen uses. Colours match the Figma screens.
import { useState, type ReactNode } from 'react'
import { ActivityIndicator, KeyboardAvoidingView, Pressable, ScrollView, StyleSheet, Text, TextInput, View, type TextInputProps } from 'react-native'
import { SafeAreaView } from 'react-native-safe-area-context'

export const colors = { ink: '#17202E', mute: '#5E6878', line: '#E2E6EC', page: '#F5F6F8', card: '#FFFFFF', gold: '#F5B82E', bad: '#B93227', badLight: '#FDEBE9' }

// Leave the title out on screens that have a header bar.
export function Screen({ title, subtitle, children }: { title?: string; subtitle?: string; children: ReactNode }) {
  return (
    <SafeAreaView style={styles.screen} edges={title ? undefined : ['left', 'right', 'bottom']}>
      <KeyboardAvoidingView style={styles.screen} behavior="padding">
        <ScrollView contentContainerStyle={styles.content} keyboardShouldPersistTaps="handled">
          {title ? <Text style={styles.title}>{title}</Text> : null}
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

export function Button({ label, onPress, busy, quiet }: { label: string; onPress: () => void; busy?: boolean; quiet?: boolean }) {
  return (
    <Pressable style={({ pressed }) => [styles.button, quiet && styles.quiet, (pressed || busy) && styles.dim]} onPress={onPress} disabled={busy} accessibilityRole="button">
      {busy ? <ActivityIndicator color={colors.ink} /> : <Text style={styles.buttonText}>{label}</Text>}
    </Pressable>
  )
}

export function Card({ title, lines, onPress }: { title: string; lines: string[]; onPress?: () => void }) {
  return (
    <Pressable style={({ pressed }) => [styles.card, pressed && styles.dim]} onPress={onPress} disabled={!onPress}>
      <Text style={styles.cardTitle}>{title}</Text>
      {lines.map((line) => <Text key={line} style={styles.cardLine}>{line}</Text>)}
    </Pressable>
  )
}

export function Choice<T extends string>({ label, options, value, onChange }: { label: string; options: { value: T; label: string }[]; value: T | null; onChange: (value: T) => void }) {
  const [search, setSearch] = useState('')
  const long = options.length > 8
  // a long list shows the chosen one and the first matches of what is typed
  const shown = !long ? options : options.filter((o) => o.value === value || o.label.toLowerCase().includes(search.trim().toLowerCase())).slice(0, 8)
  return (
    <View style={styles.field}>
      <Text style={styles.label}>{label}</Text>
      {long ? <TextInput style={styles.input} value={search} onChangeText={setSearch} placeholder="Type to search" placeholderTextColor={colors.mute} accessibilityLabel={`Search ${label}`} /> : null}
      <View style={styles.chips}>
        {shown.map((option) => (
          <Pressable key={option.value} style={[styles.chip, option.value === value && styles.chosen]} onPress={() => onChange(option.value)} accessibilityRole="radio" accessibilityState={{ checked: option.value === value }}>
            <Text style={styles.label}>{option.label}</Text>
          </Pressable>
        ))}
      </View>
    </View>
  )
}

// A temporary password is shown only once, so it is large and can be copied by holding it.
export function PasswordNote({ name, password }: { name: string; password: string }) {
  return (
    <View style={styles.card}>
      <Text style={styles.cardLine}>Temporary password for {name}</Text>
      <Text style={styles.password} selectable>{password}</Text>
      <Text style={styles.cardLine}>Give it to them now. It is shown only once and works for 7 days.</Text>
    </View>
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
  quiet: { backgroundColor: colors.card, borderWidth: 1, borderColor: colors.line },
  card: { backgroundColor: colors.card, borderWidth: 1, borderColor: colors.line, borderRadius: 14, padding: 14, gap: 4 },
  cardTitle: { fontSize: 16, fontWeight: '700', color: colors.ink },
  cardLine: { fontSize: 14, color: colors.mute },
  chips: { flexDirection: 'row', flexWrap: 'wrap', gap: 8 },
  chip: { backgroundColor: colors.card, borderWidth: 1, borderColor: colors.line, borderRadius: 20, paddingHorizontal: 16, paddingVertical: 10 },
  chosen: { backgroundColor: colors.gold, borderColor: colors.gold },
  password: { fontSize: 28, fontWeight: '700', letterSpacing: 2, color: colors.ink, paddingVertical: 8 },
  buttonText: { fontSize: 16, fontWeight: '700', color: colors.ink },
})
