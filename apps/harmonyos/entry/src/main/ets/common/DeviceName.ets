/** Device display labels are not identity keys. Empty alias resets to the public product model. */
export const MAX_DEVICE_ALIAS_LENGTH: number = 32

export function normalizeDeviceAlias(value: string): string {
  const name = value.trim()
  if (name.length > MAX_DEVICE_ALIAS_LENGTH || /[\x00-\x1F\x7F-\x9F]/.test(value)) {
    throw new Error('设备名称最多 32 个字符，不能含控制字符')
  }
  return name
}

export function resolveDeviceDisplayName(alias: string, marketName: string, model: string): string {
  for (const value of [alias, marketName, model]) {
    try {
      const normalized = normalizeDeviceAlias(value)
      if (normalized.length > 0) return normalized
    } catch (_) {}
  }
  return 'HarmonyOS'
}
