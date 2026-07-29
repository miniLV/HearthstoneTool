# Standalone macOS reconnect implementation plan

Status: approved plan, not yet implemented  
Version: v2  
Product scope: manually triggered one-click reconnect only

## Outcome

Ship a signed and notarized macOS app that can request one narrowly targeted Hearthstone game-session reconnect without Clash, Mihomo, PF, a proxy/VPN app, or a local controller.

The primary action is `请求重连`. It may shorten or skip Battlegrounds combat animation, but the product does not guarantee that outcome.

No product implementation starts until Phase 0 proves that the native architecture can meet the strict targeting and traffic-scope requirements below.

## Product boundaries

- Reconnect is triggered only by the main button or a configured global hotkey.
- No combat-phase inference, automatic trigger, retry, or fallback.
- Exactly one uniquely verified current game flow may be closed per action.
- Missing, stale, unsupported, or ambiguous evidence always produces a safe refusal.
- Port `3724`, newest flow, first flow, PID, process name, and DNS re-resolution are never selectors.
- v1 excludes prediction, combat odds, board history, screenshots, video, replay, OCR, and telemetry.
- The floating panel defaults to on and can be disabled for screenshots or screen sharing.
- The README and product UI do not mention competitors or expose legacy controller settings.

## Intended architecture

### Containing app

Owns setup, health checks, current-session log evidence, the manual action coordinator, global hotkey, main window, floating panel, diagnostics, and user-facing states. It never closes sockets directly.

### Native Network Extension

Use `NETransparentProxyProvider`, embedded in the signed app. The provider faithfully relays intercepted traffic without inspecting payload content, obtains documented per-flow source provenance, maintains an in-memory flow registry, and performs the final atomic compare-and-close.

The provider may only make a flow eligible when its system-derived signing identity and exact canonical endpoint match current-session evidence.

### Shared reconnect domain

Keep evidence types, canonical endpoints, identity rules, selection policy, refusal reasons, action results, and IPC schemas independent of SwiftUI, AppKit, filesystem APIs, and Network Extension APIs.

### Private IPC

Use an App Group mailbox with atomic versioned `Codable` request/result files and Darwin notifications as wake hints. Each action carries a UUID, sequence, issue time, expiry, phase, evidence fingerprint, and provider generation.

The channel has no listening socket, URL, or user-configured secret. Duplicate messages return the existing result and never repeat a close.

## Proposed module seams

```text
HearthstoneTool/
  App/
    Setup/
    Reconnect/
    UI/MainWindow/
    UI/FloatingPanel/
    UI/Hotkey/
    UI/DesignSystem/
    Diagnostics/
  Shared/
    ReconnectDomain/
    Evidence/
    IPC/
    Identity/
    Health/
  NativeFlowExtension/
    TransparentProxyProvider.swift
    FlowRelay.swift
    FlowRegistry.swift
    FlowIdentityReader.swift
    ReconnectCommandHandler.swift
    ProviderHealthReporter.swift
  FeasibilitySpike/
    MinimalContainingApp/
    InstrumentedTransparentProxy/
    CorrelationRecorder/
    ScopeMeasurement/
  LegacyResearchHarness/
  Tests/
```

`FeasibilitySpike` is disposable and must not grow a product UI. `LegacyResearchHarness` is non-shipping, excluded from Release, and removed after the native path passes its release gates.

## Reliability contract

1. Only an explicit button or hotkey event creates an action.
2. A second trigger while an action is active is ignored; actions are never queued.
3. An action can close at most one flow.
4. The eligible flow must carry trustworthy source provenance obtained from documented system metadata for that specific flow.
5. The provenance must satisfy a reviewed Blizzard signing-identity policy.
6. Missing audit-token or equivalent provenance is unsupported and causes refusal.
7. The provider must obtain the authoritative connected protocol, IP, and port.
8. The provider and log endpoints must normalize to the same exact IPv4/IPv6 canonical endpoint.
9. E1 and E2 must retain the same process session, log file identity, unsuperseded lifecycle record, protocol, and endpoint.
10. S1 and S2 must retain the same unique flow ID and provider generation.
11. Rotation, truncation, session change, lifecycle supersession, parse uncertainty, zero candidates, or multiple candidates causes refusal.
12. A preparation token is single-use and bound to the action, flow, evidence, registry epoch, provider generation, and expiry.
13. The registry atomically changes the selected relaying flow to `closingByAction(actionID)` before closing it.
14. A later flow is never substituted for the prepared flow.
15. Read and write directions are closed once; there is no automatic retry or broader reset.
16. Success means the selected flow is closed/tombstoned and absent from the active registry.
17. Observing a replacement flow is a separate secondary result.
18. Provider degradation or restart never weakens the rules.
19. Diagnostics retain no packet payload, raw unrelated flow details, complete raw logs, or legacy secrets.

## Action flow

```text
idle
  -> collect E1
  -> provider prepare and S1
  -> collect E2
  -> provider commit and S2
  -> atomically close selected flow
  -> verify selected flow closed
  -> success

any active state -> typed safe refusal or failure
```

The app reports `已发送重连请求` only after it confirms closure. A new verified flow may later produce `已观察到重新连接`.

## Phase 0: feasibility gate

Phase 0 uses a signed spike, one real Hearthstone session, several non-game control flows, and a clean macOS account. It creates evidence, not product features.

### 0A — Packaging and activation

Prove:

- Development and Developer ID Network Extension capabilities are available.
- The containing app and provider can be signed, notarized, stapled, and opened through Gatekeeper.
- A clean account can install, approve, validate, disable, and remove the provider.
- App Group command round-trip, schema version, and provider heartbeat work.

Write `phase0-packaging-evidence.md`. Any unavailable entitlement, undocumented activation dependency, or non-repeatable setup stops the architecture.

### 0B — Real one-to-one Hearthstone correlation

With the provider active before the target game flow:

1. Capture the relevant flow.
2. Obtain trustworthy system-derived provenance tied to that flow.
3. Resolve the source code-signing identity.
4. Obtain the authoritative connected protocol, IP, and port.
5. Canonicalize the endpoint.
6. Parse the current `GameNetLogger.log` session's unsuperseded connection record.
7. Canonicalize the logged endpoint.
8. Prove exactly one flow matches exactly one lifecycle record across E1/S1 and E2/S2.
9. Close that exact spike flow once and confirm no other flow is affected.

Write `phase0-correlation-evidence.md` with stable redacted digests.

Hard stops:

- No trustworthy provenance tied to the specific flow.
- No authoritative actual connected endpoint.
- Flow and log endpoints cannot normalize to one exact value.
- Multiple candidates remain.
- Selection requires port, ordering, name, PID, path, DNS re-resolution, or another heuristic.
- Closing the selected flow affects anything else.

### 0C — Interception scope and non-game impact

Run Hearthstone alongside browser HTTPS, a sustained download, streaming or video-call-style traffic, local-network traffic, and IPv4/IPv6 controls.

If public rules can keep non-game flows from reaching the provider, document the exact configuration and prove positive Hearthstone delivery plus negative non-game delivery after restart, sleep/wake, and a network change.

If the provider must receive broader TCP flows:

- Quantify delivered flow counts and categories.
- Measure failure count, median and p95 connection-establishment latency, throughput, CPU, memory, sleep/wake, and network-transition impact.
- Record what metadata is visible and retained.
- Prove immediate payload-blind forwarding for non-eligible flows.
- Stop and require an explicit ADR/product decision before continuing.

Write `phase0-interception-scope.md` and `phase0-scope-measurements.json`. Benchmarks alone do not authorize broad interception, and any material unrelated-network regression is a stop.

### 0D — Relay and IPC resilience

Prove bidirectional relay, backpressure, half-close, peer reset, upstream failure, provider stop/restart, sleep/wake, one network transition, registry-generation invalidation, pre-existing-flow refusal, and atomic expiring idempotent IPC.

Write `phase0-relay-ipc-evidence.md`. Crashes, duplicate close actions, stale-generation acceptance, or material unrelated-network failures stop the architecture.

### Phase 0 decision

Write `phase0-go-no-go.md` listing every experiment as passed, failed/hard stop, or requires ADR reconsideration.

A go requires 0A, 0B, and 0D to pass, plus either:

- 0C proves narrow delivery, or
- measured broader delivery is explicitly accepted in a revised ADR with no material regression.

## Implementation phases after Phase 0

1. Shared domain and fixtures: implement the pure policy, endpoint types, narrow log parser, typed refusals, and IPv4/IPv6/session-drift fixtures.
2. Observe-only provider: replace spike relay code, apply the approved interception scope, and build provenance-verified registry generations and tombstones without allowing close.
3. Dry-run IPC: execute E1 → S1 → E2 → S2, compare with the legacy harness only as research, and block on disagreement.
4. Guarded close: add single-use commit tokens, atomic close, tombstone verification, replacement observation, and internal live trials.
5. Native UI: translate the approved Open Design prototype into SwiftUI/AppKit; no WebView.
6. Release hardening: clean lifecycle, network changes, macOS version matrix, documentation, signing, and notarization.
7. Legacy deletion: remove controller code, models, settings, stored URL/secret values, tests, dependencies, and build targets. Never fall back to it.

## Native UI mapping

- Main heading: `一键重连`.
- Primary action: `请求重连`.
- Supporting copy: `在酒馆战棋战斗阶段请求重连，可能缩短或跳过部分动画。实际效果取决于游戏与网络状态。`
- States: setup required, ready, processing, close confirmed, replacement observed, safe refusal, and failure.
- Technical identity, evidence, and provider details stay under diagnostics.
- The floating control is a movable, compact, screen-edge-safe AppKit `NSPanel` hosting SwiftUI.
- Floating defaults on and persists off when disabled.
- The configurable global hotkey uses a system hotkey API without Accessibility permission and reports conflicts.
- Button, panel, and hotkey route through the same single-flight coordinator.
- VoiceOver, keyboard navigation, reduced motion, contrast, and status announcements are release requirements.

## README plan

1. `一键重连`: value statement and honest animation caveat.
2. Requirements: supported macOS versions and signed release.
3. Install: download, open, and approve the native extension.
4. Validate: healthy-state definition and first-enable restart guidance.
5. Usage: button, global hotkey, and floating panel.
6. Safe refusal: why ambiguous or stale evidence means no action.
7. Privacy and security: local processing, no payload inspection, screenshots, replay, remote controller, or telemetry.
8. Troubleshooting: approval, log access, provider health, version mismatch, restart, disable, and uninstall.
9. Development: entitlement/signing requirements and internal harness policy.
10. Limitations: manual only and no guaranteed animation skip.

## Acceptance threshold

- Phase 0 exact correlation and interception-scope gates pass.
- Every automated refusal case issues zero close calls.
- Every live ambiguity/stale-evidence injection issues zero close calls.
- One wrong-flow close blocks release.
- At least 50 manual live trials cover at least five Hearthstone sessions, two network conditions, sleep/wake, and one network transition.
- At least 49 of 50 trials confirm closure of the selected flow and observe a replacement flow within five seconds.
- Every miss has a typed, explainable result; unexplained misses block release.
- An eight-hour enabled-provider soak has zero provider crashes and no material unrelated-network regression.
- Clean install, approval, validation, upgrade, disable, uninstall, notarization, and Gatekeeper checks pass on every supported macOS major version.

## Rollback

If Phase 0 fails, stop and revise the architecture instead of adding a heuristic. If a native development build fails, disable the provider and report the error; never activate the legacy path.

If a released build regresses, ship a signed rollback that disables or removes the provider configuration safely. Delete the legacy harness only after native acceptance and a clean build, test, repository search, and notarization run.
