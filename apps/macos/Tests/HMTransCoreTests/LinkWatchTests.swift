import Foundation
import Network
import Testing
@testable import HMTransCore

@Test("Authenticated persistent stream reports remote socket closure before the heartbeat deadline")
func linkWatchReportsClosedPeer() async throws {
    let secret = String(repeating: "22", count: 32)
    let receiver = PersistentFileReceiver()
    receiver.setSelfDeviceID("fixture-pad")
    receiver.setLinkWatchAuthentication({ $0 == "fixture-mac" ? secret : nil }, onPresence: { _, _ in })
    let port = UInt16.random(in: 37000...49000)
    try receiver.start(port: port, outputDirectory: NSTemporaryDirectory(), shouldAccept: { _ in .reject(reason: "user_rejected") },
                       onConnectionResult: { _ in })
    defer { receiver.stop() }
    try await Task.sleep(for: .milliseconds(170))
    let (events, continuation) = AsyncStream<Bool>.makeStream()
    let candidate = LinkWatchClient(host: "127.0.0.1", port: port, requester: "fixture-mac",
                                    target: "fixture-pad", secret: secret,
                                    onState: { continuation.yield($0) })
    let watch = try #require(candidate)
    watch.start()
    defer { watch.cancel(); continuation.finish() }
    var iterator = events.makeAsyncIterator()
    #expect(await iterator.next() == true)
    #expect(receiver.isIdle) // idle watchers do not prevent receive-service recovery
    let start = ContinuousClock.now
    receiver.stop()
    #expect(await iterator.next() == false)
    #expect(start.duration(to: .now) < .seconds(1))
}

@Test("Watch type, target, sequence, and nonce are bound by the authentication signature")
func linkWatchAuthenticationBindsTarget() throws {
    let secret = String(repeating: "22", count: 32)
    let frame = try LinkWatchFrame(type: "link_watch", requesterDeviceId: "fixture-mac", targetDeviceId: "fixture-pad",
                                  requestId: UUID().uuidString, issuedAt: Int64(Date().timeIntervalSince1970 * 1000),
                                  sharedSecret: secret)
    let redirected = try LinkWatchFrame(type: "link_watch", requesterDeviceId: "fixture-mac", targetDeviceId: "another-pad",
                                       requestId: frame.requestId, issuedAt: frame.issuedAt, sharedSecret: secret)
    #expect(frame.signature != redirected.signature)
    #expect(frame.isAuthentic(using: secret))
    #expect(!frame.isAuthentic(using: String(repeating: "33", count: 32)))
}

@Test("Link Watch HMAC matches HarmonyOS reference vector")
func linkWatchSharedSignature() throws {
    let frame = try LinkWatchFrame(type: "link_watch", requesterDeviceId: "fixture-mac", targetDeviceId: "fixture-pad",
                                   requestId: "00000000-0000-4000-8000-000000000001", issuedAt: 1_700_000_000_000,
                                   sharedSecret: String(repeating: "22", count: 32))
    #expect(frame.signature == "5c6f69f079f335c62d00861c0db82226d2fa165881334e9092a390aa7ad0703c")
}
