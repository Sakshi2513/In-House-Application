// People type and read dates as DD-MM-YYYY; the database keeps YYYY-MM-DD.
export const showDate = (iso: string) => iso.split('-').reverse().join('-')

export const readDate = (typed: string) => {
  const match = /^(\d{1,2})[-/.](\d{1,2})[-/.](\d{4})$/.exec(typed.trim())
  return match ? `${match[3]}-${match[2].padStart(2, '0')}-${match[1].padStart(2, '0')}` : ''
}

export const today = () => {
  const now = new Date()
  return `${now.getDate()}-${now.getMonth() + 1}-${now.getFullYear()}`
}

// for reading: "Wed, 16 Dec" and "9:02 am"; a date alone is taken as that day on this phone
export const date = (iso: string) => new Date(iso.length === 10 ? `${iso}T00:00:00` : iso).toLocaleDateString('en-IN', { weekday: 'short', day: 'numeric', month: 'short' })
export const time = (iso: string) => new Date(iso).toLocaleTimeString('en-IN', { hour: 'numeric', minute: '2-digit' })
