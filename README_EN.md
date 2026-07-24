# HearthstoneTool

A macOS helper for skipping Hearthstone Battlegrounds combat animations through a controlled reconnect.

It no longer uses PF, fixed ports, or timed network blocking. The app first reads the current game-server endpoint from a `GameNetLogger.log` file created after the current Hearthstone process launched. It then checks that IP and port against two Clash-compatible controller snapshots and closes one connection only when both log evidence reads and both immutable connection identities remain stable and unique.

> Current status: the production client reads the real ClashX Pro controller on this Mac. A synthetic current-session game log plus a Hearthstone-path TCP flow completed exact selection, one per-ID close, and EOF. Real Hearthstone animation skipping remains untested; this is not official support or an account-safety guarantee.

[中文](README.md)

## Safety properties

- The controller must be an explicit-port loopback URL using `127.0.0.1`, `localhost`, or `::1`.
- The optional controller secret is stored only in macOS Keychain and is never logged.
- No administrator password, `sudo`, `pfctl`, Wi-Fi toggle, game injection, or global-network fallback.
- No fixed port/IP, fixed interruption delay, first/latest connection fallback, or close-all request.
- It does not parse players, cards, or combat phases. Raw IPs, controller IDs, and game/client/spectate fields are not copied into application logs.
- Unprovable current-session logs and missing, ambiguous, changed, or malformed targets are refused without sending DELETE.

## Requirements

- macOS 15.1 or later.
- A Clash/Mihomo-compatible core or client that you obtained and audited independently.
- TUN and process discovery must cover Hearthstone, with a local Clash-compatible HTTP controller enabled.

The app does not download, install, update, or manage a proxy core. As observed on 2026-07-22, the `MetaCubeX/mihomo` default branch does not match its historical Go-core tags. Do not run an unpinned default-branch build with elevated privileges while that provenance mismatch remains unexplained.

## One-time setup

Enable the following capabilities in your trusted Clash-compatible client. Exact configuration placement depends on that client:

```yaml
external-controller: 127.0.0.1:9090 # example only; keep your client's real port
secret: "use-a-long-random-local-secret"
find-process-mode: always
tun:
  enable: true
```

Also ensure that:

1. The controller listens on loopback only.
2. Hearthstone traffic actually passes through TUN.
3. `DIRECT` is recommended to avoid extra game latency. Selection is connection-ID based and does not require a route name; diagnostics label the flow `direct` or `proxied`.
4. You merge the snippet into your existing configuration instead of replacing its DNS/routing/proxy settings.

In HearthstoneTool settings:

1. Enter the actual `external-controller` address from your client configuration and its matching secret (for example, use `127.0.0.1:53378` when that is the configured listener; `http://` is optional).
2. Select “Test Controller”.
3. In a Battlegrounds session, select “Inspect Game-server Connection” and confirm that current-session evidence resolves to one unique connection.
4. The main action or hotkey can close a connection only when that unique game-server candidate is stable.

## Panel and settings

- The gear in the main panel opens a movable native macOS settings window.
- “Keep main panel floating” is enabled by default. Turning it off makes the main panel a normal window, which is more convenient for screenshots and screen recording. The preference is saved locally.
- Controller address, secret, connection diagnostics, and the global hotkey live on one settings page. Controller failures are reported inline.

## Conservative selector

There is one selector path and no “first Hearthstone connection” fallback:

- `GameNetLogger.log` creation and modification times must not predate the running Hearthstone process and may not be more than two seconds ahead of the local clock. Equally-new log candidates are refused.
- Only the last `Network.GotoGameServe() - address=` IP and port are parsed. `3724` was observed in the available sessions but is not hard-coded.
- Process path ending in `/Hearthstone.app/Contents/MacOS/Hearthstone`; exact process name `Hearthstone` is accepted only when the path is absent.
- TCP network type.
- Empty `host`; valid source/destination IPs and ports; a nonempty connection ID; and exact destination equality with the game log.
- Fixed sequence: evidence E1, connection C1, evidence E2, connection C2. Both endpoint reads, IDs, and immutable connection fields must match.
- Byte counters, start time, proxy chains, and routing rules are deliberately excluded from identity equality.

Three historical real Battlegrounds games on this Mac logged an explicit game-server endpoint before connecting, each using port `3724`. The app consumes the logged value instead of relying on that port. If a future Hearthstone version stops producing this evidence, the app refuses safely; never loosen it to “close the first Hearthstone connection.”

## Build and test

```bash
xcodebuild \
  -project HearthstoneTool/HearthstoneTool.xcodeproj \
  -scheme HearthstoneTool \
  -configuration Debug \
  -destination 'platform=macOS' \
  -derivedDataPath /tmp/HearthstoneTool-derived \
  CODE_SIGNING_ALLOWED=NO build
```

On 2026-07-22, two controlled mechanism checks used the production Swift client against the real ClashX Pro `7f529a` connection table. The second paired a synthetic post-launch `GameNetLogger.log` with a Hearthstone-path TCP flow: the production resolver obtained equal evidence twice, exact selection found one connection twice, exactly one DELETE removed its ID, and the process observed EOF. Diagnostics exposed only the address family and port. All temporary processes, logs, sources, and binaries were removed. This proves the log-backed per-connection close mechanism, not real-game animation skipping.

Unit tests use injected HTTP responses and never contact a live controller or mutate the game/network:

```bash
xcodebuild \
  -project HearthstoneTool/HearthstoneTool.xcodeproj \
  -scheme HearthstoneTool \
  -destination 'platform=macOS' \
  -derivedDataPath /tmp/HearthstoneTool-derived \
  CODE_SIGNING_ALLOWED=NO \
  -only-testing:HearthstoneToolTests test
```

## Known boundaries

- The app does not own the TUN lifecycle or configuration.
- The app reads only the current game-server endpoint and does not infer Hearthstone's match phase; the user must confirm timing before triggering it.
- Missing, disabled, unreadable, or unprovable current-session `GameNetLogger.log` evidence produces a safe no-op.
- An accepted DELETE plus an absent ID cannot exclude a naturally expired target; real Hearthstone behavior must confirm the intended reconnect branch.
- Unix-domain-socket controllers are not supported in the first version.
- Hearthstone updates can change the connection fingerprint; safe refusal is expected when that happens.
- Root-owned PF residue from older tools is not loaded, modified, or deleted by this app.

## Terms and account risk

Blizzard may interpret intentional reconnecting for additional action time as an unauthorized method that influences or facilitates gameplay. Do not describe this tool as ban-safe or officially permitted. Avoid ranked, tournament, and public testing involving uninformed players.

Research and the validation plan:

- [`specs/003-reliable-one-click-reconnect/research.md`](specs/003-reliable-one-click-reconnect/research.md)
- [`specs/003-reliable-one-click-reconnect/plan.md`](specs/003-reliable-one-click-reconnect/plan.md)
