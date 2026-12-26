export interface PairingStartResult { handle: number; message: ArrayBuffer }
export function pairingStart(role: number, code: ArrayBuffer, context: ArrayBuffer): PairingStartResult
export function pairingFinish(handle: number, peer: ArrayBuffer): ArrayBuffer
export function pairingAbort(handle: number): void
