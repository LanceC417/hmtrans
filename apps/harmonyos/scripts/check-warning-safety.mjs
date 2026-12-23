// Host-side SDK adapters use Node crypto and temporary files, not the Hypium
// placeholder crypto implementation. Does not substitute for HarmonyOS device testing.
import assert from 'node:assert/strict';
import * as crypto from 'node:crypto';
import * as fs from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join, resolve } from 'node:path';
import { createRequire } from 'node:module';
const require = createRequire(import.meta.url);
const ts = require(join(process.env.HMTRANS_DEVECO_HOME ?? '/Applications/DevEco-Studio.app/Contents',
  'sdk/default/openharmony/ets/build-tools/ets-loader/node_modules/typescript'));
const root = resolve(import.meta.dirname, '../entry/src/main/ets');
const tmp = fs.mkdtempSync(join(tmpdir(), 'hmtrans-warning-safety-'));
const denied = new Set();
let cryptoCalls = 0, closed = 0, failSeek = false, failWrite = false;
const cap = name => 'SystemCapability.Security.CryptoFramework.' + name;
const data = bytes => ({ data: new Uint8Array(bytes) });
const bytes = blob => Buffer.from(blob.data);
const keyPair = (publicKey, privateKey) => ({ pubKey: { key: publicKey,
  getEncoded: () => data(publicKey.export({ type: 'spki', format: 'der' })) }, priKey: { key: privateKey } });
const cryptoFramework = {
  createAsyKeyGenerator: () => { cryptoCalls++; return {
    generateKeyPairSync() { const pair = crypto.generateKeyPairSync('x25519'); return keyPair(pair.publicKey, pair.privateKey); },
    convertKeySync(blob) { return keyPair(crypto.createPublicKey({ key: bytes(blob), type: 'spki', format: 'der' })); } }; },
  createKeyAgreement: () => { cryptoCalls++; return { generateSecretSync: (pri, pub) =>
    data(crypto.diffieHellman({ privateKey: pri.key, publicKey: pub.key })) }; },
  createKdf: () => { cryptoCalls++; return { generateSecretSync: p => data(crypto.hkdfSync('sha256', p.key, p.salt, p.info, p.keySize)) }; },
  createMd: () => { cryptoCalls++; const h = crypto.createHash('sha256'); return { updateSync: b => h.update(bytes(b)), digestSync: () => data(h.digest()) }; },
  createSymKeyGenerator: () => { cryptoCalls++; return { convertKeySync: b => bytes(b) }; },
  createMac: () => { cryptoCalls++; let h; return { initSync: k => { h = crypto.createHmac('sha256', k); },
    updateSync: b => h.update(bytes(b)), doFinalSync: () => data(h.digest()) }; },
  createRandom: () => { cryptoCalls++; return { generateRandomSync: n => data(crypto.randomBytes(n)) }; },
  CryptoMode: { ENCRYPT_MODE: 0, DECRYPT_MODE: 1 },
  createCipher: () => { cryptoCalls++; let cipher, params, mode; return {
    async init(m, key, p) { mode = m; params = p; cipher = m === 0 ? crypto.createCipheriv('aes-256-gcm', key, bytes(p.iv)) :
      crypto.createDecipheriv('aes-256-gcm', key, bytes(p.iv)); cipher.setAAD(bytes(p.aad));
      if (m === 1) cipher.setAuthTag(bytes(p.authTag)); },
    async doFinal(b) { const result = Buffer.concat([cipher.update(bytes(b)), cipher.final()]);
      if (mode === 0) { params.authTag.data = new Uint8Array(cipher.getAuthTag()); }
      return data(result); }
  }; },
};
const util = { TextEncoder: class { encodeInto(s) { return new TextEncoder().encode(s); } },
  TextDecoder: { create: () => ({ decodeToString: data => new TextDecoder().decode(data) }) },
  Base64Helper: class { encodeToStringSync(s) { return Buffer.from(s).toString('base64'); }
    decodeSync(s) { return new Uint8Array(Buffer.from(s, 'base64')); } },
  generateRandomUUID: () => crypto.randomUUID() };
const positions = new Map();
const fileIo = {
  OpenMode: { CREATE: fs.constants.O_CREAT, TRUNC: fs.constants.O_TRUNC, WRITE_ONLY: fs.constants.O_WRONLY, READ_WRITE: fs.constants.O_RDWR, READ_ONLY: fs.constants.O_RDONLY },
  WhenceType: { SEEK_END: 2 },
  openSync(path, flags) { const fd = fs.openSync(path, flags); positions.set(fd, 0); return { fd }; },
  closeSync(file) { fs.closeSync(file.fd); closed++; positions.delete(file.fd); },
  readTextSync: path => fs.readFileSync(path, 'utf8'),
  lseek(fd) { if (failSeek) throw new Error('injected seek failure'); positions.set(fd, fs.fstatSync(fd).size); },
  writeSync(fd, ab) { if (failWrite) throw new Error('injected disk failure'); const b = Buffer.from(ab);
    const n = fs.writeSync(fd, b, 0, Math.min(b.length, 5), positions.get(fd)); positions.set(fd, positions.get(fd) + n); return n; },
  truncateSync: fs.truncateSync,
};
const cache = new Map();
function load(file) {
  file = resolve(file);
  if (cache.has(file)) return cache.get(file).exports;
  const module = { exports: {} }; cache.set(file, module);
  const code = ts.transpileModule(fs.readFileSync(file, 'utf8').replace(/^@Concurrent\s*$/gm, ''),
    { compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2022 } }).outputText;
  const localRequire = name => {
    if (name === '@kit.CryptoArchitectureKit') return { cryptoFramework };
    if (name === '@kit.ArkTS') return { util, taskpool: {} };
    if (name === '@kit.CoreFileKit') return { fileIo };
    if (name.endsWith('/TransferLog')) return { logWarn() {}, logError() {}, logFlow() {} };
    if (name.startsWith('.')) return load(join(dirname(file), name + '.ets'));
    throw new Error('unmocked SDK import: ' + name);
  };
  new Function('require', 'module', 'exports', 'canIUse', code)(localRequire, module, module.exports, c => !denied.has(c));
  return module.exports;
}
let pass = 0;
function check(name, run) { return Promise.resolve().then(run).then(() => { pass++; console.log('PASS', name); }); }
try {
  const p = load(join(root, 'common/PairingSecurity.ets'));
  const protocol = load(join(root, 'common/Protocol.ets'));
  const s = load(join(root, 'common/ScreenCastProtocol.ets'));
  const t = load(join(root, 'services/TreeProtocol.ets'));
  const r = load(join(root, 'services/ReceiveResumeVerifier.ets'));
  const secret = 'ab'.repeat(32);
  await check('X25519 pairing, proof and matching HKDF master secret', () => {
    const options = { code: '123456', requesterDeviceId: 'phone', requesterName: 'Phone', requesterPlatform: 'HarmonyOS',
      requesterSystemVersion: '7.0', requesterIP: '192.0.2.1', requesterPort: 51888, requesterFingerprint: 'p',
      targetDeviceId: 'mac', targetFingerprint: 'm' };
    const a = new p.PairingInitiatorSession(options);
    const b = new p.PairingResponderSession(a.request, '123456');
    const answer = a.answer(b.challenge);
    assert.equal(answer.sharedSecret, b.sharedSecret); assert.equal(answer.sharedSecret.length, 64);
    assert.equal(b.accepts(answer.confirmation), true);
    assert.equal(b.accepts({ ...answer.confirmation, proof: '00'.repeat(32) }), false);
    assert.throws(() => a.answer({ ...b.challenge, proof: '00'.repeat(32) }));
  });
  await check('missing key and KDF capabilities fail before crypto call', () => {
    denied.add(cap('Kdf')); const before = cryptoCalls;
    assert.throws(() => p.derivePurposeKey(secret, 'test')); assert.equal(cryptoCalls, before);
    denied.clear(); denied.add(cap('Key.AsymKey'));
    assert.throws(() => new p.PairingResponderSession({ securityVersion: 1 }, '123456'));
    assert.equal(cryptoCalls, before); denied.clear();
  });
  await check('HKDF and HMAC deterministic authentication, changed text rejected', () => {
    const a = p.authenticationCode(secret, 'test', 'one');
    assert.equal(a.length, 64);
    assert.equal(a, p.authenticationCode(secret, 'test', 'one'));
    assert.notEqual(a, p.authenticationCode(secret, 'test', 'two'));
    denied.add(cap('Mac')); assert.throws(() => p.authenticationCode(secret, 'test', 'one')); denied.clear();
  });
  await check('unpair, metadata and per-entry authentication reject tampering', () => {
    const unpair = p.authenticatedUnpairRequest('pad', 'fingerprint', 'mac', secret);
    assert.equal(p.verifyUnpairRequest(unpair, secret), true);
    const signed = p.authenticateFileMeta(protocol.createFileMeta('report.pdf', 123, 'a'.repeat(64),
      'mac', 'Mac', 'macOS', 'transfer-1', 'file', 'report.pdf', 123, 1, 'mac-fingerprint'), secret);
    assert.equal(p.verifyFileMetaAuthentication(signed, secret), true);
    assert.equal(p.verifyFileMetaAuthentication({ ...signed, senderName: 'changed' }, secret), false);
    const digest = '1'.repeat(64);
    const trailer = p.authenticateTreeEntry(secret, 'transfer-v2', 7, 'photos/a.jpg', 8, digest);
    assert.equal(p.verifyTreeEntryAuthentication(trailer, 'transfer-v2', 'photos/a.jpg', 8, secret), true);
    assert.equal(p.verifyTreeEntryAuthentication({ ...trailer, sha256: '2'.repeat(64) }, 'transfer-v2', 'photos/a.jpg', 8, secret), false);
  });
  await check('AES-GCM decrypt, tamper and wrong session rejected', async () => {
    const cipher = new s.ScreenCastCipher(secret, 'session-1');
    const plain = Uint8Array.of(1, 2, 3, 4).buffer, aad = Uint8Array.of(8, 9).buffer;
    const sealed = await cipher.encrypt(plain, aad);
    assert.equal(sealed.byteLength, plain.byteLength + 28);
    assert.deepEqual(new Uint8Array(await cipher.decrypt(sealed, aad)), new Uint8Array(plain));
    await assert.rejects(cipher.decrypt(sealed, Uint8Array.of(1).buffer));
    await assert.rejects(new s.ScreenCastCipher(secret, 'session-2').decrypt(sealed, aad));
    denied.add(cap('Cipher')); await assert.rejects(cipher.encrypt(plain, aad)); await assert.rejects(cipher.decrypt(sealed, aad)); denied.clear();
  });
  await check('tree manifest SHA-256 uses real digest, missing capability rejects', () => {
    const tree = { transferId: 'a', rootName: 'demo', entries: [], manifestText: '{}', manifestSha256: 'a'.repeat(64),
      totalSize: 0, fileCount: 0, version: 2 };
    const rebound = t.rebindTreeSource(tree, 'b');
    assert.equal(rebound.manifestSha256, crypto.createHash('sha256').update(rebound.manifestText).digest('hex'));
    assert.equal(rebound.version, 2);
    denied.add(cap('MessageDigest')); assert.throws(() => t.rebindTreeSource(tree, 'b')); denied.clear();
  });
  await check('sidecar partial writes, resume, failed seek descriptor cleanup, disk failure', () => {
    const sidecar = join(tmp, 'demo.sidecar');
    const header = r.receiveSidecarHeaderLine('file.bin', 8, 'ab'.repeat(32), 4);
    const rec = new r.ReceiveBlockHashRecorder(sidecar, header, 4, 0);
    rec.start(); rec.append(Uint8Array.of(1,2,3,4).buffer); rec.finish();
    assert.match(fs.readFileSync(sidecar, 'utf8'), new RegExp('0 ' + crypto.createHash('sha256').update(Uint8Array.of(1,2,3,4)).digest('hex')));
    const before = closed;
    failSeek = true; const broken = new r.ReceiveBlockHashRecorder(sidecar, header, 4, 4);
    assert.throws(() => broken.start(), /resume_recorder_start_failed/);
    assert.equal(closed, before + 1); assert.equal(positions.size, 0);
    failSeek = false;
    const resume = new r.ReceiveBlockHashRecorder(sidecar, header, 4, 4);
    resume.start(); failWrite = true;
    assert.throws(() => resume.append(Uint8Array.of(5,6,7,8).buffer), /sidecar_write_failed/);
    failWrite = false; resume.close();
    assert.equal(positions.size, 0);
    assert.equal(r.parseReceiveSidecar(fs.readFileSync(sidecar, 'utf8')).hashes.length, 1);
  });
  await check('early final response remains queued with actual UTF-8 control frames', async () => {
    const { ControlLineInbox } = load(join(root, 'services/ControlLineInbox.ets'));
    const { stringToArrayBuffer } = load(join(root, 'common/Bytes.ets'));
    const inbox = new ControlLineInbox();
    inbox.append(stringToArrayBuffer(JSON.stringify({ type: 'receive_decision', accepted: true }) + '\n' +
      JSON.stringify({ type: 'transfer_success', transferId: 'transfer-1' }) + '\n'));
    let timer;
    try {
      const actual = await Promise.race([Promise.all([inbox.nextLine(), inbox.nextLine()]),
        new Promise((_, reject) => { timer = setTimeout(() => reject(new Error('control frame timeout')), 1000); })]);
      assert.equal(JSON.parse(actual[0]).type, 'receive_decision');
      assert.equal(JSON.parse(actual[1]).type, 'transfer_success');
    } finally { clearTimeout(timer); }
  });
  console.log('PASS host safety cases:', pass);
} finally { fs.rmSync(tmp, { recursive: true, force: true }); }
