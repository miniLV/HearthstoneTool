# Hearthstone One-Click Reconnect (macOS)

A manual-only, native macOS reconnect tool. It requests a reconnect only after it can uniquely verify the current Hearthstone game-server flow. It does not require another proxy app or a local HTTP API.

Reconnect is not a promise that an animation will be skipped; that remains controlled by the game client and server.

## Current status

The native foundation is implemented: a `NETransparentProxyProvider` extension target, strict endpoint/identity/flow selection, atomic local control messages, and a redesigned manual UI with an optional floating panel.

Actual flow closure is intentionally gated on a real-device Phase 0 validation. The app must prove one-to-one linkage between the current-session log evidence, extension-observed flow, remote endpoint, and Hearthstone signing identity, and must prove the extension scope does not affect other apps. Until then it safely refuses instead of guessing by port, process name, recency, or first matching flow.

## Developer provisioning required

The extension requires a macOS Network Extension provisioning profile with the `app-proxy-provider` entitlement, signing, packaging inside the host app, and one-time system approval. The current Apple team account cannot create the required extension profile, so an authorized Team Admin must provision `com.HearthstoneTool.HearthstoneTool.NativeFlowExtension` before the live Phase 0 test can proceed.

See the [implementation plan](specs/003-reliable-one-click-reconnect/implementation-plan.md) for acceptance gates.

The tool is manual-only. It does not automatically detect combat or reconnect, and does not include odds, screenshots, history, or recording.
