---
status: accepted
---

# Make the native Network Extension the primary reconnect path

HearthstoneTool will ship as a standalone macOS app whose primary reconnect path is a signed and notarized Network Extension, rather than requiring Clash, Mihomo, PF, or a global network toggle. Users will approve the network extension once during setup; this adds Apple Developer Program, entitlement, installer, upgrade, and uninstall work, but gives ordinary users a self-contained product with per-app flow ownership and no third-party proxy configuration.

## Considered Options

- Keep the current Clash-compatible controller as the primary path: already proven on the developer machine and cheaper to maintain, but unsuitable for a download-and-use product because users must install and correctly configure a separate TUN client.
- Restore PF or interface-level interruption: rejected because it is broad, hard to attribute to one process flow, and not a supported product API.
- Bundle a general-purpose proxy core: rejected because it introduces a larger supply-chain, configuration, routing, DNS, and lifecycle surface than the narrowly scoped reconnect action requires.

## Consequences

The release pipeline must provision, sign, notarize, install, update, and cleanly uninstall the extension. Flow targeting will preserve the current fail-closed endpoint evidence and unique-target rules; adopting Network Extension does not justify a fixed-port or first-connection fallback.

This decision is conditional on a Phase 0 feasibility gate. Before product implementation, a signed spike must prove on real Hearthstone traffic that one provider flow has trustworthy system-derived source signing provenance and exactly matches one current-session log endpoint. It must also establish the transparent proxy's interception scope. Missing per-flow provenance, failure to obtain an authoritative canonical endpoint, or dependence on a heuristic is a hard stop.

If public APIs cannot prevent non-Hearthstone flows from reaching the provider, the project must measure the resulting privacy and networking surface and revisit this ADR before continuing. Broad interception is not accepted implicitly.

The first release will expose only the native path. The existing Clash-compatible controller code may remain temporarily as research evidence or an internal test harness, but it will not appear in the v1 product UI, setup guide, README contract, or supported compatibility matrix. A controller mode can be reconsidered only after a concrete need is demonstrated.

Public implementations of the same Network Extension pattern may be consulted as engineering references, but they are not product dependencies and will not be named in the user-facing README. If licensed source is later copied or adapted, its required attribution belongs in the repository's license or notice material.

Every reconnect action in v1 must be initiated explicitly by a button click or global shortcut. The app will not infer a combat phase and reconnect automatically.

Version 1 will not include combat prediction, previous-warband history, screenshots, video capture, or replay. Those features have different state, permission, maintenance, and validation requirements and must not be coupled to the reconnect path.
