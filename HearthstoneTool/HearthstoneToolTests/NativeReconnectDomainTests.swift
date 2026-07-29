import Foundation
import Testing
@testable import HearthstoneTool

struct NativeReconnectDomainTests {
    @Test func canonicalEndpointNormalizesIPv4IPv6AndMappedIPv6() {
        let ipv4 = CanonicalEndpoint.parse(address: "001.002.003.004", port: "3724")
        let mapped = CanonicalEndpoint.parse(address: "::ffff:1.2.3.4", port: "3724")
        let ipv6 = CanonicalEndpoint.parse(address: "2001:0db8:0:0:0:0:0:1", port: "443")
        let compressedIPv6 = CanonicalEndpoint.parse(address: "2001:db8::1", port: "443")

        #expect(ipv4?.address == "1.2.3.4")
        #expect(ipv4 == mapped)
        #expect(ipv6 == compressedIPv6)
    }

    @Test func canonicalEndpointRejectsInvalidAddressPortAndTransport() {
        #expect(CanonicalEndpoint.parse(address: "example.com", port: "3724") == nil)
        #expect(CanonicalEndpoint.parse(address: " 1.2.3.4", port: "3724") == nil)
        #expect(CanonicalEndpoint.parse(address: "1.2.3.4 ", port: "3724") == nil)
        #expect(CanonicalEndpoint.parse(address: "1.2.3.4", port: " 3724") == nil)
        #expect(CanonicalEndpoint.parse(address: "1.2.3.4", port: "0") == nil)
        #expect(CanonicalEndpoint.parse(address: "1.2.3.4", port: "65536") == nil)
        #expect(CanonicalEndpoint.parse(address: "1.2.3.4", port: "3724", transport: .tcp) != nil)
        #expect(TransportProtocol(rawValue: "udp") == nil)
    }

    @Test func flowSelectionSelectsOnlyExactVerifiedRelayingFlow() {
        let endpoint = makeEndpoint(address: "203.0.113.8", port: "3724")
        let evidence = GameFlowEvidence(endpoint: endpoint, expectedSigningIdentifier: "com.blizzard.hearthstone")
        let candidate = GameFlowCandidate(
            id: UUID(),
            endpoint: endpoint,
            signingIdentifier: evidence.expectedSigningIdentifier,
            lifecycle: .relaying
        )

        #expect(FlowSelectionPolicy.select(evidence: evidence, candidates: [candidate]) == .selected(candidate))
    }

    @Test func flowSelectionReturnsTypedSafeRefusals() {
        let endpoint = makeEndpoint(address: "203.0.113.8", port: "3724")
        let evidence = GameFlowEvidence(endpoint: endpoint, expectedSigningIdentifier: "com.blizzard.hearthstone")
        let matching = GameFlowCandidate(
            id: UUID(), endpoint: endpoint,
            signingIdentifier: evidence.expectedSigningIdentifier,
            lifecycle: .relaying
        )

        #expect(FlowSelectionPolicy.select(evidence: evidence, candidates: []) == .safeRefusal(.noVerifiedFlow))

        let samePortDifferentEndpoint = GameFlowCandidate(
            id: UUID(),
            endpoint: makeEndpoint(address: "203.0.113.9", port: "3724"),
            signingIdentifier: evidence.expectedSigningIdentifier,
            lifecycle: .relaying
        )
        #expect(
            FlowSelectionPolicy.select(evidence: evidence, candidates: [samePortDifferentEndpoint])
                == .safeRefusal(.noVerifiedFlow)
        )

        let secondMatching = GameFlowCandidate(
            id: UUID(), endpoint: endpoint,
            signingIdentifier: evidence.expectedSigningIdentifier,
            lifecycle: .relaying
        )
        #expect(
            FlowSelectionPolicy.select(evidence: evidence, candidates: [matching, secondMatching])
                == .safeRefusal(.ambiguousVerifiedFlows(2))
        )

        let wrongIdentity = GameFlowCandidate(
            id: UUID(), endpoint: endpoint,
            signingIdentifier: "com.example.other",
            lifecycle: .relaying
        )
        #expect(
            FlowSelectionPolicy.select(evidence: evidence, candidates: [wrongIdentity])
                == .safeRefusal(.signingIdentityMismatch)
        )

        let nonRelaying = GameFlowCandidate(
            id: UUID(), endpoint: endpoint,
            signingIdentifier: evidence.expectedSigningIdentifier,
            lifecycle: .connecting
        )
        #expect(
            FlowSelectionPolicy.select(evidence: evidence, candidates: [nonRelaying])
                == .safeRefusal(.flowNotRelayable)
        )
    }

    private func makeEndpoint(address: String, port: String) -> CanonicalEndpoint {
        guard let endpoint = CanonicalEndpoint.parse(address: address, port: port) else {
            fatalError("test fixture endpoint must be valid")
        }
        return endpoint
    }
}
