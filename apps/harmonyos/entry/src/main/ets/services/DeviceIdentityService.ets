import { deviceInfo } from '@kit.BasicServicesKit'
import { resolveDeviceDisplayName } from '../common/DeviceName'

/** Public product model and app-local alias; no access to the system's private display name. */
export class DeviceIdentityService {
  deviceName(alias: string): string {
    return resolveDeviceDisplayName(alias, deviceInfo.marketName ?? '', deviceInfo.productModel ?? '')
  }

  systemVersion(): string {
    const value = deviceInfo.displayVersion.trim()
    const version = value.match(/\d+(?:\.\d+){2,3}/)?.[0] ?? value
    const servicePack = value.match(/SP\d+/i)?.[0]?.toUpperCase() ?? ''
    return `HarmonyOS${version}${servicePack.length > 0 ? ` ${servicePack}` : ''}`
  }
}
