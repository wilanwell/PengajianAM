export function readProjectKey(
  jsonName: string,
  fallbackNames: string[],
): string | null {
  try {
    const keys: unknown = JSON.parse(Deno.env.get(jsonName) ?? 'null')
    if (keys && typeof keys === 'object' && !Array.isArray(keys)) {
      const values = keys as Record<string, unknown>
      for (const value of [values.default, ...Object.values(values)]) {
        if (typeof value === 'string' && value.trim()) return value.trim()
      }
    }
  } catch { /* Do not log credentials. */ }
  for (const name of fallbackNames) {
    const value = Deno.env.get(name)?.trim()
    if (value) return value
  }
  return null
}
