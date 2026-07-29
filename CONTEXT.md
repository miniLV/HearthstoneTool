# Hearthstone Reconnect

This context defines the language for a standalone macOS utility that requests a narrowly targeted Hearthstone game-session reconnect.

## Language

**Reconnect Action**:
A request initiated only by an explicit button click or global shortcut to close exactly one verified Hearthstone game-server flow so the game can reconnect itself. It is never triggered automatically from inferred game phases.
_Avoid_: Pull the plug, global disconnect, network cut

**One-click Reconnect**:
The user-facing name for the Reconnect Action. The primary button is labeled "请求重连". Supporting copy may explain that reconnecting during Battlegrounds combat can shorten or skip combat animation, but must not promise that outcome.
_Avoid_: Guaranteed animation skip, automatic skip

**Standalone Mode**:
The primary product mode that owns the required local flow interception through a native macOS Network Extension and does not require Clash or another proxy client.
_Avoid_: Clash-free mode, built-in proxy

**Native Flow Provider**:
The signed macOS Network Extension that transparently relays Hearthstone flows and can close one verified game flow on request.
_Avoid_: VPN, packet filter, bundled proxy

**Game Flow**:
The unique Hearthstone TCP flow whose remote endpoint matches current-session game-log evidence.
_Avoid_: Hearthstone connection, latest connection, port 3724 connection

**Safe Refusal**:
An outcome where the app performs no reconnect action because it cannot prove one unique, current game flow.
_Avoid_: Disconnect failed, no-op error

**Previous Warband**:
A structured snapshot of a previously observed opponent board that can be rendered later.
_Avoid_: Previous screenshot, replay

## Scope

Version 1 contains only manually triggered reconnect actions and the setup, status, diagnostics, and recovery surfaces required to make them reliable. The panel floats above other windows by default and exposes a setting to disable floating for screenshots or screen sharing. Combat prediction, previous-warband history, screenshots, video capture, and event replay are outside the v1 product.
