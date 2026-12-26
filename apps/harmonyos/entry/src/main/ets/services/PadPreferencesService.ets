import { common } from '@kit.AbilityKit'
import { BusinessError } from '@kit.BasicServicesKit'
import { preferences } from '@kit.ArkData'
import { asset } from '@kit.AssetStoreKit'
import { cryptoFramework } from '@kit.CryptoArchitectureKit'
import { toHex, stringToArrayBuffer } from '../common/Bytes'
import { HMTRANS_SECURITY_VERSION } from '../common/PairingSecurity'
import { util } from '@kit.ArkTS'
import { DEFAULT_CAST_PORT, DEFAULT_PORT, DISCOVERY_PORT } from '../common/Protocol'
import { errorText } from '../common/ErrorText'

const NAME: string = 'HMTrans'
const TRUST_KEY: string = 'trustedDeviceIdsV3DeviceSnapshot'

export interface PadPreferencesSnapshot {
  host: string
  remotePort: string
  localTcpPort: string
  discoveryPort: string
  deviceId: string
  identityFingerprint: string
  deviceAlias: string
  trustedDeviceIds: Array<string>
  trustedFingerprints: Map<string, string>
  trustedSharedSecrets: Map<string, string>
  trustedSecurityVersions: Map<string, number>
  castPort: string
  castResolution: string
  castFrameRate: number
  backgroundProtectionEnabled: boolean
  autoReceiveTrustedEnabled: boolean
  receiverEnabled: boolean
  discoveryEnabled: boolean
  receiveDirectoryUri: string
}

const TRUST_IDS_V4: string = 'trustedDeviceIdsV4'
function pairingAlias(deviceId: string): Uint8Array {
  // Stable bounded alias; even an unusual peer ID cannot collide with other app assets.
  if (!canIUse('SystemCapability.Security.CryptoFramework.MessageDigest')) {
    throw new Error('设备不支持配对密钥标识算法')
  }
  try {
    // @SuppressWarnings syscap
    const digest = cryptoFramework.createMd('SHA256')
    digest.updateSync({ data: new Uint8Array(stringToArrayBuffer(deviceId)) })
    return new Uint8Array(stringToArrayBuffer(`hmtrans-pairing-v2-${toHex(digest.digestSync().data)}`))
  } catch (err) {
    throw new Error(errorText(err))
  }
}
function missingAsset(err: Error): boolean {
  return (err as BusinessError).code === 24000002
}
async function readPairingSecret(id: string): Promise<string | undefined> {
  const query: asset.AssetMap = new Map()
  query.set(asset.Tag.ALIAS, pairingAlias(id))
  query.set(asset.Tag.RETURN_TYPE, asset.ReturnType.ALL)
  try {
    const result = await asset.query(query)
    if (!result.length) return undefined
    const raw = result[0].get(asset.Tag.SECRET)
    if (!(raw instanceof Uint8Array)) return undefined
    const value = util.TextDecoder.create('utf-8').decodeToString(raw)
    return /^[0-9a-f]{64}$/.test(value) ? value : undefined
  } catch (err) {
    if (missingAsset(err as Error)) return undefined
    throw err as Error
  }
}
async function writePairingSecret(id: string, secret: string): Promise<void> {
  if (!/^[0-9a-f]{64}$/.test(secret)) throw new Error('无效配对密钥')
  const attrs: asset.AssetMap = new Map()
  attrs.set(asset.Tag.ALIAS, pairingAlias(id))
  attrs.set(asset.Tag.SECRET, new Uint8Array(stringToArrayBuffer(secret)))
  attrs.set(asset.Tag.ACCESSIBILITY, asset.Accessibility.DEVICE_FIRST_UNLOCKED)
  attrs.set(asset.Tag.SYNC_TYPE, asset.SyncType.NEVER)
  attrs.set(asset.Tag.CONFLICT_RESOLUTION, asset.ConflictResolution.OVERWRITE)
  try { await asset.add(attrs) } catch (err) { throw new Error(errorText(err)) }
}
async function removePairingSecret(id: string): Promise<void> {
  const query: asset.AssetMap = new Map()
  query.set(asset.Tag.ALIAS, pairingAlias(id))
  try { await asset.remove(query) } catch (err) { if (!missingAsset(err as Error)) throw err as Error }
}
function decodeTrustIds(text: string, legacy: string): Array<string> {
  if (!text.length) return legacy.length ? legacy.split(',') : []
  try { return JSON.parse(text) as Array<string> } catch (_) { return [] }
}

/** 用户设置与安装身份的强类型持久化边界。 */
export class PadPreferencesService {
  private saveTail: Promise<void> = Promise.resolve()
  async load(context: common.UIAbilityContext): Promise<PadPreferencesSnapshot> {
    try {
      const store = await preferences.getPreferences(context, NAME)
      let deviceId = await store.get('deviceId', '') as string
      let fingerprint = await store.get('identityFingerprint', '') as string
      if (deviceId.length === 0) deviceId = `pad-${Date.now()}-${Math.floor(Math.random() * 100000)}`
      if (fingerprint.length === 0) fingerprint = util.generateRandomUUID(false).replace(/-/g, '').toLowerCase()
      await store.put('deviceId', deviceId)
      await store.put('identityFingerprint', fingerprint)
      await store.flush()

      const trustedText = await store.get(TRUST_KEY, '') as string
      const ids = decodeTrustIds(await store.get(TRUST_IDS_V4, '') as string, trustedText)
      const trustedFingerprints: Map<string, string> = new Map()
      const trustedSharedSecrets: Map<string, string> = new Map()
      const trustedSecurityVersions: Map<string, number> = new Map()
      try {
        const values = JSON.parse(await store.get('trustedDeviceFingerprintsV1', '{}') as string) as Record<string, string>
        Object.keys(values).forEach((key: string) => trustedFingerprints.set(key, values[key]))
      } catch (_) {}
      try {
        const values = JSON.parse(await store.get('trustedSecurityVersionsV1', '{}') as string) as Record<string, number>
        Object.keys(values).forEach((key: string) => trustedSecurityVersions.set(key, values[key]))
      } catch (_) {}
      // Legacy v1 keys must be re-paired after the security upgrade, not migrated
      // as trusted v2 keys. Device IDs, fingerprints and transfer history remain.
      for (const id of ids) {
        if (trustedSecurityVersions.get(id) !== HMTRANS_SECURITY_VERSION) continue
        const value = await readPairingSecret(id)
        if (value !== undefined) trustedSharedSecrets.set(id, value)
      }
      // Remove the obsolete plaintext key field only after the secure read succeeds.
      await store.delete('trustedSharedSecretsV1')
      await store.flush()

      const legacyCastQuality = await store.get('castQuality', 'balanced') as string
      const legacyResolution = legacyCastQuality === 'smooth' ? '720p' :
        legacyCastQuality === 'quality' ? '2k' : '1080p'
      const legacyFrameRate = legacyCastQuality === 'smooth' ? 30 : 60
      return {
        host: await store.get('lastHost', '') as string,
        remotePort: await store.get('lastPort', `${DEFAULT_PORT}`) as string,
        localTcpPort: await store.get('localTcpPort', `${DEFAULT_PORT}`) as string,
        discoveryPort: await store.get('discoveryPort', `${DISCOVERY_PORT}`) as string,
        deviceId,
        identityFingerprint: fingerprint,
        deviceAlias: await store.get('deviceAliasV1', '') as string,
        trustedDeviceIds: ids,
        trustedFingerprints,
        trustedSharedSecrets,
        trustedSecurityVersions,
        castPort: await store.get('castPort', `${DEFAULT_CAST_PORT}`) as string,
        castResolution: await store.get('castResolution', legacyResolution) as string,
        castFrameRate: await store.get('castFrameRate', legacyFrameRate) as number,
        backgroundProtectionEnabled: await store.get('backgroundProtectionEnabled', true) as boolean,
        autoReceiveTrustedEnabled: await store.get('autoReceiveTrustedEnabled', true) as boolean,
        receiverEnabled: await store.get('receiverEnabled', true) as boolean,
        discoveryEnabled: await store.get('discoveryEnabled', true) as boolean,
        receiveDirectoryUri: await store.get('receiveDirectoryUri', '') as string,
      }
    } catch (err) {
      throw new Error(`偏好读取失败：${errorText(err)}`)
    }
  }

  /** Friendly label only; never changes the installation ID, fingerprint, or trust. */
  async saveDeviceAlias(context: common.UIAbilityContext, alias: string): Promise<void> {
    try {
      const store = await preferences.getPreferences(context, NAME)
      await store.put('deviceAliasV1', alias)
      await store.flush()
    } catch (err) { throw new Error(errorText(err)) }
  }

  /** 记住用户授权过的接收目录 URI；授权本身由 fileshare 持久化，这里只存地址。 */
  async saveReceiveDirectoryUri(context: common.UIAbilityContext, uri: string): Promise<void> {
    try {
      const store = await preferences.getPreferences(context, NAME)
      await store.put('receiveDirectoryUri', uri)
      await store.flush()
    } catch (err) {
      throw new Error(`接收目录保存失败：${errorText(err)}`)
    }
  }

  async saveTarget(context: common.UIAbilityContext, host: string, port: string): Promise<void> {
    try {
      const store = await preferences.getPreferences(context, NAME)
      await store.put('lastHost', host); await store.put('lastPort', port); await store.flush()
    } catch (err) {
      throw new Error(`目标地址保存失败：${errorText(err)}`)
    }
  }

  async savePorts(context: common.UIAbilityContext, tcp: string, udp: string, cast: string): Promise<void> {
    try {
      const store = await preferences.getPreferences(context, NAME)
      await store.put('localTcpPort', tcp)
      await store.put('discoveryPort', udp)
      await store.put('castPort', cast)
      await store.flush()
    } catch (err) {
      throw new Error(`端口设置保存失败：${errorText(err)}`)
    }
  }

  async saveTrust(context: common.UIAbilityContext, ids: Array<string>, fingerprints: Map<string, string>,
    sharedSecrets?: Map<string, string>, securityVersions?: Map<string, number>): Promise<void> {
    const idSnapshot = ids.slice()
    const fingerprintSnapshot = new Map(fingerprints)
    const secretSnapshot = new Map(sharedSecrets ?? new Map<string, string>())
    const versionSnapshot = new Map(securityVersions ?? new Map<string, number>())
    const work = this.saveTail.catch(() => {}).then(async () => {
      const store = await preferences.getPreferences(context, NAME)
      const oldIds = decodeTrustIds(await store.get(TRUST_IDS_V4, '') as string,
        await store.get(TRUST_KEY, '') as string)
      const values: Record<string, string> = {}
      const versions: Record<string, number> = {}
      for (const id of idSnapshot) {
        const fingerprint = fingerprintSnapshot.get(id)
        if (fingerprint !== undefined) values[id] = fingerprint
        const version = versionSnapshot.get(id)
        if (version !== undefined) versions[id] = version
        const secret = secretSnapshot.get(id)
        if (version === HMTRANS_SECURITY_VERSION && secret !== undefined) await writePairingSecret(id, secret)
      }
      await store.put(TRUST_IDS_V4, JSON.stringify(idSnapshot))
      await store.put(TRUST_KEY, idSnapshot.join(','))
      await store.put('trustedDeviceFingerprintsV1', JSON.stringify(values))
      await store.put('trustedSecurityVersionsV1', JSON.stringify(versions))
      await store.delete('trustedSharedSecretsV1')
      await store.flush()
      for (const id of oldIds) {
        if (idSnapshot.indexOf(id) < 0) await removePairingSecret(id)
      }
    })
    this.saveTail = work
    try { await work } catch (err) { throw new Error(`配对信任保存失败：${errorText(err)}`) }
  }

  async saveCastSettings(context: common.UIAbilityContext, resolution: string, frameRate: number): Promise<void> {
    try {
      const store = await preferences.getPreferences(context, NAME)
      await store.put('castResolution', resolution)
      await store.put('castFrameRate', frameRate)
      await store.flush()
    } catch (err) {
      throw new Error(`投屏设置保存失败：${errorText(err)}`)
    }
  }

  async saveBoolean(context: common.UIAbilityContext, key: string, value: boolean): Promise<void> {
    try {
      const store = await preferences.getPreferences(context, NAME)
      await store.put(key, value)
      await store.flush()
    } catch (err) {
      throw new Error(`设置保存失败：${errorText(err)}`)
    }
  }

}
