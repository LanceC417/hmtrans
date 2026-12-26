import pairing from 'libhmtrans_pairing.so'
import { cryptoFramework } from '@kit.CryptoArchitectureKit'
import { util } from '@kit.ArkTS'
import { stringToArrayBuffer, toHex } from './Bytes'
import {
  FileMeta,
  ReceiveDecision,
  createReceiveDecision,
  receiveDecisionAuthenticationText,
  PairingChallenge,
  PairingConfirmation,
  PairingRequest,
  PairingResponse,
  pairingContext,
  pairingTranscript,
  TreeEntryResult,
  UnpairRequest,
  LinkWatchFrame,
  linkWatchAuthenticationText,
  createPairingRequest,
  createUnpairRequest,
  fileMetaAuthenticationText,
  unpairAuthenticationText,
} from './Protocol'

export const HMTRANS_SECURITY_VERSION: number = 2

export interface PairingInitiatorOptions {
  requesterDeviceId: string
  requesterName: string
  requesterPlatform: string
  requesterSystemVersion: string
  requesterIP: string
  requesterPort: number
  requesterFingerprint: string
  targetDeviceId: string
  targetFingerprint: string
  code: string
}

export interface PairingInitiatorAnswer {
  confirmation: PairingConfirmation
  sharedSecret: string
}

/** One-shot SPAKE2 状态通过原生桥接共享，不在 ArkTS 重新实现密码学。 */
export class PairingInitiatorSession {
  readonly request: PairingRequest
  private handle: number = 0

  constructor(options: PairingInitiatorOptions) {
    const code = options.code.replace(/\D/g, '')
    if (code.length !== 6) throw new Error('请输入六位配对码')
    const initial = createPairingRequest(options.requesterDeviceId, options.requesterName,
      options.requesterPlatform, options.requesterSystemVersion, options.requesterIP, options.requesterPort,
      options.requesterFingerprint, options.targetDeviceId, options.targetFingerprint,
      util.generateRandomUUID(false).toLowerCase(), '', HMTRANS_SECURITY_VERSION)
    const state = pairing.pairingStart(0, stringToArrayBuffer(code), stringToArrayBuffer(pairingContext(initial)))
    this.handle = state.handle
    initial.requesterPublicKey = base64Encode(new Uint8Array(state.message))
    this.request = initial
  }

  abort(): void {
    if (this.handle !== 0) pairing.pairingAbort(this.handle)
    this.handle = 0
  }

  answer(challenge: PairingChallenge): PairingInitiatorAnswer {
    if (!challenge.accepted || challenge.requestId !== this.request.requestId ||
      challenge.securityVersion !== HMTRANS_SECURITY_VERSION) {
      throw new Error(challenge.reason ?? '安全配对要求两端更新')
    }
    if (challenge.expiresAt !== undefined && Date.now() > challenge.expiresAt) throw new Error('配对挑战已过期')
    const peer = base64Decode(challenge.responderPublicKey)
    if (peer.length !== 33 || this.handle === 0) throw new Error('安全配对消息无效')
    const handle = this.handle
    this.handle = 0
    const shared = new Uint8Array(pairing.pairingFinish(handle, peer.buffer.slice(peer.byteOffset, peer.byteOffset + peer.byteLength)))
    try {
      const transcript = pairingTranscript(this.request, challenge.responderPublicKey)
      const authKey = pairingAuthenticationKey(shared, transcript)
      const expected = hmacHex(authKey, `responder|${transcript}`)
      if (!secureHexEquals(challenge.proof, expected)) throw new Error('配对码错误或握手身份不匹配')
      return {
        confirmation: { type: 'pairing_confirmation', requestId: this.request.requestId,
          proof: hmacHex(authKey, `requester|${transcript}`) },
        sharedSecret: pairingMasterSecret(shared, transcript),
      }
    } finally { shared.fill(0) }
  }
}

export class PairingResponderSession {
  readonly challenge: PairingChallenge
  readonly sharedSecret: string
  private expectedProof: string

  constructor(request: PairingRequest, codeValue: string) {
    const code = codeValue.replace(/\D/g, '')
    if (code.length !== 6 || request.securityVersion !== HMTRANS_SECURITY_VERSION) throw new Error('无效安全配对请求')
    const peer = base64Decode(request.requesterPublicKey)
    if (peer.length !== 33) throw new Error('无效安全配对消息')
    const state = pairing.pairingStart(1, stringToArrayBuffer(code), stringToArrayBuffer(pairingContext(request)))
    const message = base64Encode(new Uint8Array(state.message))
    const shared = new Uint8Array(pairing.pairingFinish(state.handle,
      peer.buffer.slice(peer.byteOffset, peer.byteOffset + peer.byteLength)))
    try {
      const transcript = pairingTranscript(request, message)
      const authKey = pairingAuthenticationKey(shared, transcript)
      const issuedAt = Date.now()
      this.challenge = {
        type: 'pairing_challenge', accepted: true, requestId: request.requestId,
        responderPublicKey: message, proof: hmacHex(authKey, `responder|${transcript}`),
        securityVersion: HMTRANS_SECURITY_VERSION, reason: null, issuedAt, expiresAt: issuedAt + 120000,
      }
      this.expectedProof = hmacHex(authKey, `requester|${transcript}`)
      this.sharedSecret = pairingMasterSecret(shared, transcript)
    } finally { shared.fill(0) }
  }

  accepts(confirmation: PairingConfirmation): boolean {
    return confirmation.type === 'pairing_confirmation' && confirmation.requestId === this.challenge.requestId &&
      Date.now() <= (this.challenge.expiresAt ?? 0) && secureHexEquals(confirmation.proof, this.expectedProof)
  }
}

export function pairingResponseProof(sharedSecret: string, requestId: string): string {
  return authenticationCode(sharedSecret, 'pairing-final-v2', requestId)
}

export function verifyPairingResponse(response: PairingResponse, requestId: string, sharedSecret: string): void {
  if (!response.accepted) return
  if (response.securityVersion !== HMTRANS_SECURITY_VERSION || response.requestId !== requestId ||
    !response.proof || !secureHexEquals(response.proof, pairingResponseProof(sharedSecret, requestId))) {
    throw new Error('配对最终确认无效')
  }
}

/** 用 HKDF 为不同协议用途派生独立的 256 位子密钥。 */
export function derivePurposeKey(secretHex: string, purpose: string, context: string = ''): Uint8Array {
  const master = hexToBytes(secretHex)
  if (master.length !== 32) throw new Error('该配对缺少安全密钥，请删除设备后重新配对')
  return hkdf(master, utf8('HMTrans|security-v1'), utf8(`HMTrans|${purpose}|${context}`))
}

export function authenticationCode(secretHex: string, purpose: string, canonicalText: string,
  context: string = ''): string {
  return hmacHex(derivePurposeKey(secretHex, purpose, context), canonicalText)
}

export function secureHexEquals(lhs: string, rhs: string): boolean {
  const left = hexToBytes(lhs)
  const right = hexToBytes(rhs)
  if (left.length === 0 || left.length !== right.length) return false
  let difference = 0
  for (let index = 0; index < left.length; index++) difference |= left[index] ^ right[index]
  return difference === 0
}

export function authenticatedReceiveDecision(meta: FileMeta, resumeOffset: number,
  sharedSecret?: string): ReceiveDecision {
  const decision = createReceiveDecision(true, undefined, resumeOffset)
  if (sharedSecret === undefined || meta.authenticationVersion === undefined) return decision
  if (!verifyFileMetaAuthentication(meta, sharedSecret)) throw new Error('文件元数据认证失败')
  const proof = authenticationCode(sharedSecret, 'receive-decision-auth-v1',
    receiveDecisionAuthenticationText(decision, meta))
  return createReceiveDecision(true, undefined, resumeOffset, proof)
}

export function verifyReceiveDecision(decision: ReceiveDecision, meta: FileMeta, sharedSecret?: string): void {
  if (decision.type !== 'receive_decision') throw new Error('接收方响应类型非法')
  if (!decision.accepted || sharedSecret === undefined) return
  const expected = authenticationCode(sharedSecret, 'receive-decision-auth-v1',
    receiveDecisionAuthenticationText(decision, meta))
  if (!decision.receiverProof || !secureHexEquals(decision.receiverProof, expected)) {
    throw new Error('接收方身份验证失败，请将两端 HM互传更新到安全版本')
  }
}

export function authenticateFileMeta(meta: FileMeta, secretHex: string): FileMeta {
  const authenticationId = util.generateRandomUUID(false).toLowerCase()
  const issuedAt = Date.now()
  const unsigned: FileMeta = copyFileMeta(meta, HMTRANS_SECURITY_VERSION, authenticationId, issuedAt, '')
  const signature = authenticationCode(secretHex, 'file-transfer-auth-v1', fileMetaAuthenticationText(unsigned))
  return copyFileMeta(unsigned, HMTRANS_SECURITY_VERSION, authenticationId, issuedAt, signature)
}

export function verifyFileMetaAuthentication(meta: FileMeta, secretHex: string,
  now: number = Date.now(), allowedClockSkewMs: number = 5 * 60 * 1000): boolean {
  if (meta.authenticationVersion !== HMTRANS_SECURITY_VERSION || !meta.authenticationId ||
    !Number.isSafeInteger(meta.issuedAt) || Math.abs(now - (meta.issuedAt ?? 0)) > allowedClockSkewMs ||
    !meta.signature) return false
  const expected = authenticationCode(secretHex, 'file-transfer-auth-v1', fileMetaAuthenticationText(meta))
  return secureHexEquals(meta.signature, expected)
}

/** tree-v2 哈希尾帧认证文本：字段拼接规则与 file_meta 认证文本一致。 */
export function treeEntryAuthenticationText(transferId: string, index: number, path: string,
  size: number, sha256: string): string {
  const fields: Array<string> = [transferId, `${index}`, path, `${size}`, sha256]
  return fields.map((value: string) => {
    const bytes = new Uint8Array(stringToArrayBuffer(value))
    return `${bytes.length}:${value}`
  }).join('|')
}

export function authenticateTreeEntry(secretHex: string, transferId: string, index: number,
  path: string, size: number, sha256: string): TreeEntryResult {
  return {
    type: 'tree_entry',
    transferId,
    index,
    sha256,
    signature: authenticationCode(secretHex, 'tree-entry-auth-v1',
      treeEntryAuthenticationText(transferId, index, path, size, sha256)),
  }
}

export function verifyTreeEntryAuthentication(result: TreeEntryResult, transferId: string,
  path: string, size: number, secretHex: string): boolean {
  if (result.type !== 'tree_entry' || result.transferId !== transferId ||
    result.sha256.length !== 64 || !result.signature) return false
  const expected = authenticationCode(secretHex, 'tree-entry-auth-v1',
    treeEntryAuthenticationText(transferId, result.index, path, size, result.sha256))
  return secureHexEquals(result.signature, expected)
}

export function authenticatedUnpairRequest(requesterDeviceId: string, requesterFingerprint: string,
  targetDeviceId: string, secretHex: string): UnpairRequest {
  const requestId = util.generateRandomUUID(false).toLowerCase()
  const issuedAt = Date.now()
  const unsigned = createUnpairRequest(requesterDeviceId, requesterFingerprint, targetDeviceId,
    requestId, issuedAt, '')
  return createUnpairRequest(requesterDeviceId, requesterFingerprint, targetDeviceId,
    requestId, issuedAt, authenticationCode(secretHex, 'unpair-control-auth-v1', unpairAuthenticationText(unsigned)))
}

export function verifyUnpairRequest(request: UnpairRequest, secretHex: string,
  now: number = Date.now(), allowedClockSkewMs: number = 30 * 1000): boolean {
  if (!request.requestId || !Number.isSafeInteger(request.issuedAt) ||
    Math.abs(now - request.issuedAt) > allowedClockSkewMs || !request.signature) return false
  const expected = authenticationCode(secretHex, 'unpair-control-auth-v1', unpairAuthenticationText(request))
  return secureHexEquals(request.signature, expected)
}

export function signLinkWatchFrame(type: 'link_watch_open' | 'link_watch_challenge' | 'link_watch' | 'link_watch_ack',
  requesterDeviceId: string, targetDeviceId: string, requestId: string, issuedAt: number,
  secretHex: string, connectionNonce: string): LinkWatchFrame {
  const frame: LinkWatchFrame = { type, requesterDeviceId, targetDeviceId, requestId, issuedAt, connectionNonce, signature: '' }
  frame.signature = authenticationCode(secretHex, 'link-watch-v2', linkWatchAuthenticationText(frame))
  return frame
}

export function createLinkWatchFrame(requesterDeviceId: string, targetDeviceId: string,
  secretHex: string, connectionNonce: string = 'open', sequence: number = 0): LinkWatchFrame {
  return signLinkWatchFrame(connectionNonce === 'open' ? 'link_watch_open' : 'link_watch',
    requesterDeviceId, targetDeviceId, util.generateRandomUUID(false).toLowerCase(), sequence, secretHex, connectionNonce)
}

export function verifyLinkWatchFrame(frame: LinkWatchFrame, secretHex: string): boolean {
  if (!frame || ['link_watch_open', 'link_watch_challenge', 'link_watch', 'link_watch_ack'].indexOf(frame.type) < 0 ||
    typeof frame.requesterDeviceId !== 'string' || frame.requesterDeviceId.length === 0 ||
    frame.requesterDeviceId.length > 128 || typeof frame.targetDeviceId !== 'string' ||
    frame.targetDeviceId.length === 0 || frame.targetDeviceId.length > 128 ||
    typeof frame.requestId !== 'string' || frame.requestId.length === 0 || frame.requestId.length > 80 ||
    typeof frame.connectionNonce !== 'string' || !frame.connectionNonce.length || frame.connectionNonce.length > 80 ||
    typeof frame.signature !== 'string' || !/^[0-9a-f]{64}$/.test(frame.signature) ||
    !/^[0-9a-f]{64}$/.test(secretHex) ||
    !Number.isSafeInteger(frame.issuedAt) || frame.issuedAt < 0) return false
  try {
    return secureHexEquals(frame.signature, authenticationCode(secretHex, 'link-watch-v2', linkWatchAuthenticationText(frame)))
  } catch (_) { return false }
}

export function matchesLinkWatchAck(ack: LinkWatchFrame, request: LinkWatchFrame, secretHex: string): boolean {
  return !!ack && ack.type === 'link_watch_ack' && ack.requestId === request.requestId &&
    ack.issuedAt === request.issuedAt && ack.requesterDeviceId === request.requesterDeviceId &&
    ack.targetDeviceId === request.targetDeviceId && ack.connectionNonce === request.connectionNonce &&
    verifyLinkWatchFrame(ack, secretHex)
}

function copyFileMeta(meta: FileMeta, authenticationVersion: number, authenticationId: string,
  issuedAt: number, signature: string): FileMeta {
  const copy: FileMeta = {
    type: meta.type, app: meta.app, version: meta.version, transferId: meta.transferId,
    senderDeviceId: meta.senderDeviceId, senderName: meta.senderName, senderPlatform: meta.senderPlatform,
    fileName: meta.fileName, fileSize: meta.fileSize, sha256: meta.sha256, chunkSize: meta.chunkSize,
    totalChunks: meta.totalChunks, resumeSupported: meta.resumeSupported, sourceKind: meta.sourceKind,
    payloadKind: meta.payloadKind, sourceName: meta.sourceName, sourceSize: meta.sourceSize,
    sourceFileCount: meta.sourceFileCount, senderFingerprint: meta.senderFingerprint,
    authenticationVersion, authenticationId, issuedAt, signature,
  }
  // 目录树字段必须原样带过去：签名重算会重建整个对象，漏掉它们会让接收端
  // 读不到清单长度而直接判定「目录树清单大小非法」。它们不参与认证文本，
  // 因此补齐不影响与旧版本的签名互验。
  if (meta.manifestSize !== undefined) copy.manifestSize = meta.manifestSize
  if (meta.entryCount !== undefined) copy.entryCount = meta.entryCount
  if (meta.treeVersion !== undefined) copy.treeVersion = meta.treeVersion
  if (meta.dedupe !== undefined) copy.dedupe = meta.dedupe
  return copy
}

function pairingAuthenticationKey(shared: Uint8Array, transcript: string): Uint8Array {
  return hkdf(shared, sha256(utf8(transcript)), utf8('HMTrans|pairing-auth-v2'))
}

function pairingMasterSecret(shared: Uint8Array, transcript: string): string {
  return toHex(hkdf(shared, sha256(utf8(transcript)), utf8('HMTrans|master-secret-v2')))
}

function hkdf(key: Uint8Array, salt: Uint8Array, info: Uint8Array): Uint8Array {
  try {
    if (!canIUse('SystemCapability.Security.CryptoFramework.Kdf')) {
      throw new Error('当前设备不支持 HKDF 密钥派生')
    }
    // @SuppressWarnings syscap
    const kdf = cryptoFramework.createKdf('HKDF|SHA256|EXTRACT_AND_EXPAND')
    const params: cryptoFramework.HKDFSpec = {
      algName: 'HKDF',
      key,
      salt,
      info,
      keySize: 32,
    }
    return kdf.generateSecretSync(params).data
  } catch (_) {
    throw new Error('HKDF 密钥派生失败')
  }
}

function sha256(value: Uint8Array): Uint8Array {
  try {
    if (!canIUse('SystemCapability.Security.CryptoFramework.MessageDigest')) {
      throw new Error('当前设备不支持 SHA-256 摘要')
    }
    // @SuppressWarnings syscap
    const digest = cryptoFramework.createMd('SHA256')
    digest.updateSync({ data: value })
    return digest.digestSync().data
  } catch (_) {
    throw new Error('SHA-256 摘要失败')
  }
}

function hmacHex(keyBytes: Uint8Array, text: string): string {
  try {
    if (!canIUse('SystemCapability.Security.CryptoFramework.Key.SymKey') || !canIUse('SystemCapability.Security.CryptoFramework.Mac')) {
      throw new Error('当前设备不支持 HMAC-SHA256')
    }
    // @SuppressWarnings syscap
    const generator = cryptoFramework.createSymKeyGenerator('HMAC')
    const key = generator.convertKeySync({ data: keyBytes })
    // @SuppressWarnings syscap
    const mac = cryptoFramework.createMac('SHA256')
    mac.initSync(key)
    mac.updateSync({ data: utf8(text) })
    return toHex(mac.doFinalSync().data)
  } catch (_) {
    throw new Error('HMAC-SHA256 认证失败')
  }
}

function utf8(value: string): Uint8Array {
  return new Uint8Array(stringToArrayBuffer(value))
}

function base64Encode(value: Uint8Array): string {
  return new util.Base64Helper().encodeToStringSync(value)
}

function base64Decode(value: string): Uint8Array {
  return new util.Base64Helper().decodeSync(value)
}

function hexToBytes(value: string): Uint8Array {
  if (!value.length || value.length % 2 !== 0) return new Uint8Array()
  const result = new Uint8Array(value.length / 2)
  for (let index = 0; index < result.length; index++) {
    const byte = Number.parseInt(value.slice(index * 2, index * 2 + 2), 16)
    if (!Number.isFinite(byte)) return new Uint8Array()
    result[index] = byte
  }
  return result
}
