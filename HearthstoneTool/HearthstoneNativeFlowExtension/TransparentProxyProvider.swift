import NetworkExtension

/// The native provider boundary for Phase 0.
///
/// This provider deliberately installs no catch-all route and declines flows
/// until a real-device validation has proved an exact Hearthstone flow
/// correlation and acceptable traffic scope. Returning `false` preserves the
/// system's normal routing and is the safe default while that proof is absent.
final class TransparentProxyProvider: NETransparentProxyProvider {
    override func startProxy(
        options: [String: Any]? = nil,
        completionHandler: @escaping (Error?) -> Void
    ) {
        let settings = NETransparentProxyNetworkSettings(tunnelRemoteAddress: "HearthstoneTool")
        settings.includedNetworkRules = []
        setTunnelNetworkSettings(settings, completionHandler: completionHandler)
    }

    override func stopProxy(
        with reason: NEProviderStopReason,
        completionHandler: @escaping () -> Void
    ) {
        completionHandler()
    }

    override func handleNewFlow(_ flow: NEAppProxyFlow) -> Bool {
        // A future Phase 0-approved implementation may inspect the public
        // flow metadata and remoteFlowEndpoint here, then relay exactly one
        // selected TCP flow. There is intentionally no fallback by port,
        // process name, recency, or first matching connection.
        false
    }
}
