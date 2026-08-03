# HS Quick Reconnect

> A manual macOS reconnect helper for Hearthstone Battlegrounds: skip the chosen combat animation and reclaim time for the next turn.

Windows players have several integrated options in the HDT ecosystem. Public macOS approaches have more often meant firewall rules, scripts, or quitting and reopening the game. HS Quick Reconnect turns the manual network step into a native macOS panel: you trigger it yourself, and it closes only one verified game-server flow so Hearthstone can reconnect.

Long combat animations can create the real Battlegrounds problem: the next shop phase begins before you have time to think. This project does not automate decisions or timing. It is a user-triggered tool intended to trade a selected combat animation for more time in the next turn.

| Good fit | Not a fit |
| --- | --- |
| macOS Battlegrounds players already running ClashX / ClashX Pro or another compatible local Controller | Windows users, users without a local Controller, automatic triggering, or any expectation of a risk-free guarantee |
| Players who confirm timing themselves and explicitly use the button or global hotkey | Tools that inspect match phase, take the entire Mac offline, toggle Wi-Fi, or inject into the game |

## 60-second start

1. Enable a loopback `external-controller`, `secret`, `find-process-mode: always`, and a TUN covering Hearthstone traffic in ClashX / ClashX Pro; see the example below.
2. Open **炉石快连**, enter the same Controller address and `secret`, then select “Test Controller”.
3. In a Battlegrounds game, decide the timing yourself and use “Skip Combat Animation” or your configured global hotkey.

The app refuses to act when the Controller is missing, the game-server candidate is not unique, log evidence changes, or connection identity cannot be verified. That is intentional protection, not a failed button.

## Why reconnect instead of disconnect everything?

“One-click disconnect” is familiar community language, but this app does not turn off Wi-Fi, restart ClashX, or close every connection. It requests a close for one verified game-server flow only after current-session log evidence and two Controller snapshots agree; the client reconnects on its own. That makes the behavior more controlled than fixed ports, fixed delays, or “close the first connection” approaches.

It no longer uses PF, fixed ports, or timed network blocking. The app first reads the current game-server endpoint from a `GameNetLogger.log` file created after the current Hearthstone process launched. It then checks that IP and port against two Clash-compatible controller snapshots and closes one connection only when both log evidence reads and both immutable connection identities remain stable and unique.

> **Required dependency:** this is not a standalone network-disconnect app. Before using it, install and run ClashX / ClashX Pro or another Clash Controller-compatible client; enable its local Controller with a secret and a TUN that covers Hearthstone traffic. Downloading this app alone does not work.

> Locally verified: with Hearthstone traffic handled by a ClashX Controller, the app can close one verified game-server flow and Hearthstone reconnects. A local test skipped the target combat animation. This is not official support, a guaranteed outcome, or an account-safety guarantee.

[中文](README.md)

## Download and install

Download the latest `.dmg` or `.zip` from [Releases](../../releases), then move `HSQuickReconnect.app` to Applications.

Release builds are Developer ID signed and notarized by Apple, so they should open normally. Do not disable Gatekeeper system-wide or run unknown installer scripts.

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

## One-time setup: ClashX Controller

Enable the following capabilities in your trusted ClashX / ClashX Pro configuration. `~/.config/clash/config.yaml` is a common location; use the location your client actually manages:

```yaml
external-controller: 127.0.0.1:53378 # example only; use your real listener port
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

Restart ClashX after saving. Keep the controller on loopback only; do not bind it to `0.0.0.0`, a LAN address, or a public address.

## Using HS Quick Reconnect

1. Open the gear menu and enter the configured `external-controller` address and matching secret. `http://` is optional.
2. Save, then select “Test Controller”. `Unauthorized` normally means the secret differs; `Connection refused` normally means the port is wrong or ClashX has not restarted.
3. In a Battlegrounds game, confirm the timing yourself and use “Inspect Game-server Connection” to verify one candidate.
4. Use “Skip Combat Animation” or the configured global hotkey. The app validates two log reads and two controller snapshots, then closes that one flow once.

This requests a reconnect for the selected game-server flow only; it does not take the Mac offline, toggle Wi-Fi, or restart ClashX. It may shorten or skip the target animation, and refuses safely if it cannot verify the timing or target.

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
  -project HearthstoneTool/HSQuickReconnect.xcodeproj \
  -scheme HSQuickReconnect \
  -configuration Debug \
  -destination 'platform=macOS' \
  -derivedDataPath /tmp/HSQuickReconnect-derived \
  CODE_SIGNING_ALLOWED=NO build
```

## Release a version

Pushing a `v*` tag builds the Release app and creates a GitHub Release containing both a DMG and ZIP:

```bash
git tag v0.1.0
git push origin v0.1.0
```

The workflow uses the same signing/notarization secret contract as Paytick. Before the first release, add these repository Actions secrets: `BUILD_CERTIFICATE_BASE64`, `P12_PASSWORD`, `KEYCHAIN_PASSWORD`, `CODE_SIGN_IDENTITY`, `APPLE_ID`, `APPLE_APP_PASSWORD`, and `APPLE_TEAM_ID`. Missing secrets fail before publishing; the workflow never labels an unsigned build as a release.

On 2026-07-22, two controlled mechanism checks used the production Swift client against the real ClashX Pro `7f529a` connection table. The second paired a synthetic post-launch `GameNetLogger.log` with a Hearthstone-path TCP flow: the production resolver obtained equal evidence twice, exact selection found one connection twice, exactly one DELETE removed its ID, and the process observed EOF. A later local Hearthstone test confirmed that this path triggers a reconnect and skips the target combat animation. Diagnostics expose only the address family and port.

Unit tests use injected HTTP responses and never contact a live controller or mutate the game/network:

```bash
xcodebuild \
  -project HearthstoneTool/HSQuickReconnect.xcodeproj \
  -scheme HSQuickReconnect \
  -destination 'platform=macOS' \
  -derivedDataPath /tmp/HSQuickReconnect-derived \
  CODE_SIGNING_ALLOWED=NO \
  -only-testing:HSQuickReconnectTests test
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

## Feedback and contributions

This is an independent project and is not affiliated with or endorsed by Blizzard Entertainment. Read [the contributing guide](CONTRIBUTING.md) before opening an issue. Never include a Controller `secret`, complete game logs, or raw connection IDs; follow the [security policy](SECURITY.md) for vulnerabilities.

Research and the validation plan:

- [`specs/003-reliable-one-click-reconnect/research.md`](specs/003-reliable-one-click-reconnect/research.md)
- [`specs/003-reliable-one-click-reconnect/plan.md`](specs/003-reliable-one-click-reconnect/plan.md)
