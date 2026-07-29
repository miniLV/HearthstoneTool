import Foundation

public enum FlowLifecycle: String, Codable, Sendable {
    case relaying
    case connecting
    case closing
    case closed
}

public struct GameFlowCandidate: Equatable, Sendable {
    public let id: UUID
    public let endpoint: CanonicalEndpoint
    public let signingIdentifier: String
    public let lifecycle: FlowLifecycle

    public init(
        id: UUID,
        endpoint: CanonicalEndpoint,
        signingIdentifier: String,
        lifecycle: FlowLifecycle
    ) {
        self.id = id
        self.endpoint = endpoint
        self.signingIdentifier = signingIdentifier
        self.lifecycle = lifecycle
    }
}

public struct GameFlowEvidence: Equatable, Sendable {
    public let endpoint: CanonicalEndpoint
    public let expectedSigningIdentifier: String

    public init(endpoint: CanonicalEndpoint, expectedSigningIdentifier: String) {
        self.endpoint = endpoint
        self.expectedSigningIdentifier = expectedSigningIdentifier
    }
}

public enum SafeRefusalReason: Equatable, Sendable {
    case noVerifiedFlow
    case ambiguousVerifiedFlows(Int)
    case signingIdentityMismatch
    case flowNotRelayable
}

public enum FlowSelectionDecision: Equatable, Sendable {
    case selected(GameFlowCandidate)
    case safeRefusal(SafeRefusalReason)
}

public enum FlowSelectionPolicy {
    public static func select(
        evidence: GameFlowEvidence,
        candidates: [GameFlowCandidate]
    ) -> FlowSelectionDecision {
        let endpointCandidates = candidates.filter { $0.endpoint == evidence.endpoint }
        guard !endpointCandidates.isEmpty else {
            return .safeRefusal(.noVerifiedFlow)
        }

        let identityCandidates = endpointCandidates.filter {
            $0.signingIdentifier == evidence.expectedSigningIdentifier
        }
        guard !identityCandidates.isEmpty else {
            return .safeRefusal(.signingIdentityMismatch)
        }

        let relayingCandidates = identityCandidates.filter { $0.lifecycle == .relaying }
        guard !relayingCandidates.isEmpty else {
            return .safeRefusal(.flowNotRelayable)
        }
        guard relayingCandidates.count == 1, let candidate = relayingCandidates.first else {
            return .safeRefusal(.ambiguousVerifiedFlows(relayingCandidates.count))
        }
        return .selected(candidate)
    }
}
