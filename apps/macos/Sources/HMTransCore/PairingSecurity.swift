import CryptoKit
import CHMTransPairing
import Foundation

public let hmTransSecurityVersion = 2

/// 一次配对挑战的有效期。挑战本身只用于证明「持有当前六位码」，
/// 必须在短窗口内完成确认；接收端剩余的配对码展示窗口可能更短，取两者较小值。
public let hmTransPairingChallengeTTLSeconds: Int64 = 120

/// 接收端批准一次配对时返回当前仍有效的六位码；只有握手证明通过后才落盘长期密钥。
public struct PairingAuthorization: @unchecked Sendable {
    public let code: String
    private let establishmentHandler: @Sendable (String) throws -> Void

    public init(code: String, onEstablished: @escaping @Sendable (String) throws -> Void) {
        self.code = code.filter(\.isNumber)
        self.establishmentHandler = onEstablished
    }

    func establish(sharedSecret: String) throws {
        try establishmentHandler(sharedSecret)
    }
}

public struct PairingOutcome: Sendable {
    public let response: PairingResponse
    /// SPAKE2 六位码认证交换后派生的 256 位主密钥；它从不出现在网络消息中。
    public let sharedSecret: String?

    public init(response: PairingResponse, sharedSecret: String?) {
        self.response = response
        self.sharedSecret = sharedSecret
    }
}

/// One-shot native handle. The Rust core uses password-authenticated exchange instead of
/// exposing a deterministic verifier derived from a bare Diffie-Hellman share.
private final class PairingNativeSession: @unchecked Sendable {
    private let lock = NSLock()
    private var handle: UInt32
    let message: Data

    init(role: UInt8, code: String, context: String) throws {
        let password = Array(code.utf8)
        let binding = Array(context.utf8)
        var output = [UInt8](repeating: 0, count: 33)
        let id = password.withUnsafeBufferPointer { pass in
            binding.withUnsafeBufferPointer { binding in
                output.withUnsafeMutableBufferPointer { out in
                    hm_pair_start(role, pass.baseAddress, pass.count, binding.baseAddress, binding.count, out.baseAddress)
                }
            }
        }
        guard id != 0 else { throw HMTransError.protocolError("无法启动安全配对") }
        handle = id
        message = Data(output)
    }

    func finish(peer: Data) throws -> Data {
        try lock.withLock {
            let id = handle
            handle = 0
            var out = [UInt8](repeating: 0, count: 32)
            defer { out.withUnsafeMutableBufferPointer { buffer in buffer.initialize(repeating: 0) } }
            let ok = peer.withUnsafeBytes { input in
                out.withUnsafeMutableBufferPointer { buffer in
                    hm_pair_finish(id, input.bindMemory(to: UInt8.self).baseAddress, input.count, buffer.baseAddress)
                }
            }
            guard ok == 1 else { throw HMTransError.rejected("安全配对消息无效或已失效") }
            return Data(out)
        }
    }

    deinit { hm_pair_abort(handle) }
}

struct PairingInitiatorState: Sendable {
    private let session: PairingNativeSession
    let request: PairingRequest

    init(
        requesterDeviceId: String, requesterName: String, requesterPlatform: String,
        requesterSystemVersion: String, requesterIP: String, requesterPort: UInt16,
        requesterFingerprint: String, targetDeviceId: String, targetFingerprint: String, code: String
    ) throws {
        let normalizedCode = code.filter { $0.isASCII && $0.isNumber }
        guard normalizedCode.utf8.count == 6 else { throw HMTransError.usage("请输入六位配对码") }
        let requestID = UUID().uuidString.lowercased()
        func makeRequest(_ message: String) -> PairingRequest {
            PairingRequest(requesterDeviceId: requesterDeviceId, requesterName: requesterName,
                requesterPlatform: requesterPlatform, requesterSystemVersion: requesterSystemVersion,
                requesterIP: requesterIP, requesterPort: requesterPort, requesterFingerprint: requesterFingerprint,
                targetDeviceId: targetDeviceId, targetFingerprint: targetFingerprint,
                requestId: requestID, requesterPublicKey: message)
        }
        let context = makeRequest("").pakeContext
        let native = try PairingNativeSession(role: 0, code: normalizedCode, context: context)
        session = native
        request = makeRequest(native.message.base64EncodedString())
    }

    func answer(_ challenge: PairingChallenge) throws -> (PairingConfirmation, String) {
        if challenge.accepted && challenge.isExpired() {
            throw HMTransError.rejected("配对挑战已过期，请刷新配对码后重试")
        }
        guard challenge.type == "pairing_challenge", challenge.accepted,
              challenge.requestId == request.requestId,
              challenge.securityVersion == hmTransSecurityVersion,
              let peer = Data(base64Encoded: challenge.responderPublicKey), peer.count == 33
        else { throw HMTransError.rejected(challenge.reason ?? "安全配对要求两端更新") }
        let shared = try session.finish(peer: peer)
        let transcript = request.authenticationTranscript(responderPublicKey: challenge.responderPublicKey)
        let keys = PairingDerivedKeys(shared: shared, transcript: transcript)
        guard secureDataEquals(Data(hexEncodedPairing: challenge.proof),
                              hmacSHA256(key: keys.authenticationKey, text: "responder|\(transcript)"))
        else { throw HMTransError.rejected("配对码错误或握手身份不匹配") }
        return (PairingConfirmation(requestId: request.requestId,
                    proof: hmacSHA256(key: keys.authenticationKey, text: "requester|\(transcript)").hexString),
                keys.masterKey.withUnsafeBytes { Data($0).hexString })
    }
}

struct PairingResponderState: Sendable {
    let challenge: PairingChallenge
    let masterSecret: String
    private let expectedConfirmation: Data

    init(request: PairingRequest, code: String) throws {
        let normalizedCode = code.filter { $0.isASCII && $0.isNumber }
        guard normalizedCode.utf8.count == 6, request.securityVersion == hmTransSecurityVersion,
              let peer = Data(base64Encoded: request.requesterPublicKey), peer.count == 33
        else { throw HMTransError.protocolError("无效安全配对请求") }
        let native = try PairingNativeSession(role: 1, code: normalizedCode, context: request.pakeContext)
        let responderPublicKey = native.message.base64EncodedString()
        let shared = try native.finish(peer: peer)
        let transcript = request.authenticationTranscript(responderPublicKey: responderPublicKey)
        let keys = PairingDerivedKeys(shared: shared, transcript: transcript)
        let issuedAt = Int64(Date().timeIntervalSince1970 * 1_000)
        challenge = PairingChallenge(accepted: true, requestId: request.requestId,
            responderPublicKey: responderPublicKey,
            proof: hmacSHA256(key: keys.authenticationKey, text: "responder|\(transcript)").hexString,
            securityVersion: hmTransSecurityVersion, issuedAt: issuedAt,
            expiresAt: issuedAt + hmTransPairingChallengeTTLSeconds * 1_000)
        expectedConfirmation = hmacSHA256(key: keys.authenticationKey, text: "requester|\(transcript)")
        masterSecret = keys.masterKey.withUnsafeBytes { Data($0).hexString }
    }

    func accepts(_ confirmation: PairingConfirmation) -> Bool {
        confirmation.type == "pairing_confirmation" && confirmation.requestId == challenge.requestId
            && secureDataEquals(Data(hexEncodedPairing: confirmation.proof), expectedConfirmation)
    }
}

private struct PairingDerivedKeys {
    let authenticationKey: SymmetricKey
    let masterKey: SymmetricKey

    init(shared: Data, transcript: String) {
        let salt = Data(SHA256.hash(data: Data(transcript.utf8)))
        let key = SymmetricKey(data: shared)
        authenticationKey = HKDF<SHA256>.deriveKey(inputKeyMaterial: key, salt: salt,
            info: Data("HMTrans|pairing-auth-v2".utf8), outputByteCount: 32)
        masterKey = HKDF<SHA256>.deriveKey(inputKeyMaterial: key, salt: salt,
            info: Data("HMTrans|master-secret-v2".utf8), outputByteCount: 32)
    }
}

public func pairingResponseProof(sharedSecret: String, requestId: String) throws -> String {
    try hmTransAuthenticationCode(sharedSecret: sharedSecret, purpose: "pairing-final-v2",
        canonicalText: requestId)
}

/// 从配对主密钥派生用途隔离子密钥，避免文件认证、控制认证和媒体加密共用原始密钥。
public func hmTransDerivedKey(sharedSecret: String, purpose: String, context: String = "") throws -> SymmetricKey {
    guard let master = Data(hexEncodedPairing: sharedSecret), master.count == 32 else {
        throw HMTransError.protocolError("该配对缺少安全密钥，请删除设备后重新配对")
    }
    return HKDF<SHA256>.deriveKey(
        inputKeyMaterial: SymmetricKey(data: master),
        salt: Data("HMTrans|security-v1".utf8),
        info: Data("HMTrans|\(purpose)|\(context)".utf8),
        outputByteCount: 32
    )
}

public func hmTransAuthenticationCode(
    sharedSecret: String,
    purpose: String,
    canonicalText: String,
    context: String = ""
) throws -> String {
    let key = try hmTransDerivedKey(sharedSecret: sharedSecret, purpose: purpose, context: context)
    return hmacSHA256(key: key, text: canonicalText).hexString
}

public func hmTransSecureHexEquals(_ lhs: String, _ rhs: String) -> Bool {
    secureDataEquals(Data(hexEncodedPairing: lhs), Data(hexEncodedPairing: rhs))
}

/// 在发送任何文件字节或目录清单之前，要求配对接收方证明持有长期密钥。
/// 仅独立 CLI/测试显式未配置配对密钥时保留原始不认证路径。
public func authenticatedReceiveDecision(meta: FileMeta, resumeOffset: Int64,
                                         sharedSecret: String?) throws -> ReceiveDecision {
    let decision = ReceiveDecision(accepted: true, reason: nil, resumeOffset: resumeOffset)
    guard let sharedSecret, meta.authenticationVersion != nil else { return decision }
    guard verifyFileMetaAuthentication(meta, sharedSecret: sharedSecret) else {
        throw HMTransError.protocolError("文件元数据认证失败")
    }
    let proof = try hmTransAuthenticationCode(sharedSecret: sharedSecret,
        purpose: "receive-decision-auth-v1", canonicalText: decision.authenticationText(for: meta))
    return ReceiveDecision(accepted: true, reason: nil, resumeOffset: resumeOffset, receiverProof: proof)
}

public func verifyReceiveDecision(_ decision: ReceiveDecision, meta: FileMeta, sharedSecret: String?) throws {
    guard decision.type == "receive_decision" else { throw HMTransError.protocolError("接收方响应类型非法") }
    guard decision.accepted else { return }
    guard let sharedSecret else { return }
    guard let proof = decision.receiverProof,
          let expected = try? hmTransAuthenticationCode(sharedSecret: sharedSecret,
              purpose: "receive-decision-auth-v1", canonicalText: decision.authenticationText(for: meta)),
          hmTransSecureHexEquals(proof, expected) else {
        throw HMTransError.rejected("接收方身份验证失败，请将两端 HM互传更新到安全版本")
    }
}

public func authenticatedFileMeta(_ meta: FileMeta, sharedSecret: String) throws -> FileMeta {
    let authenticationID = UUID().uuidString.lowercased()
    let issuedAt = Int64(Date().timeIntervalSince1970 * 1_000)
    let unsigned = FileMeta(
        type: meta.type, app: meta.app, version: meta.version, transferId: meta.transferId,
        senderDeviceId: meta.senderDeviceId, senderName: meta.senderName,
        senderPlatform: meta.senderPlatform, fileName: meta.fileName, fileSize: meta.fileSize,
        sha256: meta.sha256, chunkSize: meta.chunkSize, totalChunks: meta.totalChunks,
        resumeSupported: meta.resumeSupported, sourceKind: meta.sourceKind, payloadKind: meta.payloadKind,
        sourceName: meta.sourceName, sourceSize: meta.sourceSize, sourceFileCount: meta.sourceFileCount,
        senderFingerprint: meta.senderFingerprint, authenticationVersion: hmTransSecurityVersion,
        authenticationId: authenticationID, issuedAt: issuedAt, signature: "",
        manifestSize: meta.manifestSize, entryCount: meta.entryCount, treeVersion: meta.treeVersion,
        dedupe: meta.dedupe
    )
    let signature = try hmTransAuthenticationCode(
        sharedSecret: sharedSecret,
        purpose: "file-transfer-auth-v1",
        canonicalText: unsigned.canonicalAuthenticationText
    )
    // 目录树字段必须原样带过去：签名重算会重建整个对象，漏掉它们会让接收端
    // 读不到清单长度而直接判定「目录树清单大小非法」。它们不参与认证文本，
    // 因此补齐不影响与旧版本的签名互验。
    return FileMeta(
        type: unsigned.type, app: unsigned.app, version: unsigned.version, transferId: unsigned.transferId,
        senderDeviceId: unsigned.senderDeviceId, senderName: unsigned.senderName,
        senderPlatform: unsigned.senderPlatform, fileName: unsigned.fileName, fileSize: unsigned.fileSize,
        sha256: unsigned.sha256, chunkSize: unsigned.chunkSize, totalChunks: unsigned.totalChunks,
        resumeSupported: unsigned.resumeSupported, sourceKind: unsigned.sourceKind, payloadKind: unsigned.payloadKind,
        sourceName: unsigned.sourceName, sourceSize: unsigned.sourceSize, sourceFileCount: unsigned.sourceFileCount,
        senderFingerprint: unsigned.senderFingerprint, authenticationVersion: unsigned.authenticationVersion,
        authenticationId: unsigned.authenticationId, issuedAt: unsigned.issuedAt, signature: signature,
        manifestSize: unsigned.manifestSize, entryCount: unsigned.entryCount,
        treeVersion: unsigned.treeVersion, dedupe: unsigned.dedupe
    )
}

// MARK: - tree-v2 逐条目哈希认证

/// tree-v2 的哈希尾帧不随清单一起被 file_meta 签名覆盖，因此必须单独认证；
/// 字段拼接规则与 file_meta 认证文本一致（UTF-8 字节长度 + 冒号 + 原值，用竖线连接）。
public func treeEntryAuthenticationText(
    transferId: String,
    index: Int,
    path: String,
    size: Int64,
    sha256: String
) -> String {
    [transferId, String(index), path, String(size), sha256]
        .map { "\($0.utf8.count):\($0)" }
        .joined(separator: "|")
}

public func authenticateTreeEntry(
    sharedSecret: String,
    transferId: String,
    index: Int,
    path: String,
    size: Int64,
    sha256: String
) throws -> TreeEntryResult {
    let signature = try hmTransAuthenticationCode(
        sharedSecret: sharedSecret,
        purpose: "tree-entry-auth-v1",
        canonicalText: treeEntryAuthenticationText(
            transferId: transferId,
            index: index,
            path: path,
            size: size,
            sha256: sha256
        )
    )
    return TreeEntryResult(
        transferId: transferId,
        index: index,
        sha256: sha256,
        signature: signature
    )
}

public func verifyTreeEntryAuthentication(
    _ result: TreeEntryResult,
    transferId: String,
    path: String,
    size: Int64,
    sharedSecret: String
) -> Bool {
    guard result.type == "tree_entry",
          result.transferId == transferId,
          result.sha256.count == 64,
          let signature = result.signature,
          let expected = try? hmTransAuthenticationCode(
              sharedSecret: sharedSecret,
              purpose: "tree-entry-auth-v1",
              canonicalText: treeEntryAuthenticationText(
                  transferId: transferId,
                  index: result.index,
                  path: path,
                  size: size,
                  sha256: result.sha256
              )
          )
    else { return false }
    return hmTransSecureHexEquals(signature, expected)
}

/// 无符号边界由报告溢出的整数减法处理，避免不可信 Int64 时间戳导致崩溃。
public func hmTransTimestampIsFresh(_ timestamp: Int64, now: Int64, allowedSkew: Int64) -> Bool {
    guard allowedSkew >= 0 else { return false }
    let (delta, overflow) = now.subtractingReportingOverflow(timestamp)
    return !overflow && delta >= -allowedSkew && delta <= allowedSkew
}

public func verifyFileMetaAuthentication(
    _ meta: FileMeta,
    sharedSecret: String,
    nowMilliseconds: Int64 = Int64(Date().timeIntervalSince1970 * 1_000),
    allowedClockSkewMilliseconds: Int64 = 5 * 60 * 1_000
) -> Bool {
    guard meta.authenticationVersion == hmTransSecurityVersion,
          meta.authenticationId?.isEmpty == false,
          let issuedAt = meta.issuedAt,
          hmTransTimestampIsFresh(issuedAt, now: nowMilliseconds, allowedSkew: allowedClockSkewMilliseconds),
          let signature = meta.signature,
          let expected = try? hmTransAuthenticationCode(
              sharedSecret: sharedSecret,
              purpose: "file-transfer-auth-v1",
              canonicalText: meta.canonicalAuthenticationText
          )
    else { return false }
    return hmTransSecureHexEquals(signature, expected)
}

private func hmacSHA256(key: SymmetricKey, text: String) -> Data {
    Data(HMAC<SHA256>.authenticationCode(for: Data(text.utf8), using: key))
}

private func secureDataEquals(_ lhs: Data?, _ rhs: Data?) -> Bool {
    guard let lhs, let rhs, !lhs.isEmpty, lhs.count == rhs.count else { return false }
    return zip(lhs, rhs).reduce(UInt8(0)) { $0 | ($1.0 ^ $1.1) } == 0
}

private extension Data {
    init?(hexEncodedPairing text: String) {
        guard text.count.isMultiple(of: 2) else { return nil }
        var bytes: [UInt8] = []
        bytes.reserveCapacity(text.count / 2)
        var index = text.startIndex
        while index < text.endIndex {
            let next = text.index(index, offsetBy: 2)
            guard let byte = UInt8(text[index..<next], radix: 16) else { return nil }
            bytes.append(byte)
            index = next
        }
        self.init(bytes)
    }

    var hexString: String { map { String(format: "%02x", $0) }.joined() }
}
