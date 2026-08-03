# HS Quick Reconnect

![HS Quick Reconnect: decide, verify one flow, reconnect, play](docs/readme/hero-en.png)

> A manual macOS reconnect helper for Hearthstone Battlegrounds. Skip the combat animation you choose and reclaim the next turn.

Windows players have established tools in the HDT ecosystem. On macOS, common alternatives are firewall rules, scripts, or restarting the game. **HS Quick Reconnect never decides timing for you**: you press the button, it verifies one game-server flow, and Hearthstone reconnects.

[中文](README.md) · [Research and validation](specs/003-reliable-one-click-reconnect/research.md)

## What you need

- macOS 15.1+
- ClashX / ClashX Pro or another running **Clash-compatible Controller**
- A TUN that actually handles Hearthstone traffic
- Your own timing decision

> This is not a standalone network-disconnect app. Without a local Controller, secret, and TUN, installing the app alone cannot work.

## Three steps

### 1. Enable a local Controller

Merge these capabilities into your existing Clash-compatible configuration. Do not replace your DNS, routing, or proxy rules.

    external-controller: 127.0.0.1:53378 # example: use your real port
    secret: "use a long, random local secret"
    find-process-mode: always
    tun:
      enable: true

The Controller must listen only on 127.0.0.1, localhost, or ::1 — never on LAN or public addresses. Restart ClashX after saving.

### 2. Connect HS Quick Reconnect

Open the app → gear button → enter the same Controller address and secret → **Save** → **Test Controller**.

- Unauthorized usually means the secret differs.
- Connection refused usually means the port is wrong or ClashX has not restarted.

### 3. Trigger only when you decide

In Battlegrounds, first use “Inspect Game-server Connection”. Only when it shows one candidate should you use “Skip Combat Animation” or your global hotkey.

## What it does / does not do

| It does | It does not |
| --- | --- |
| Finds the current game-server endpoint from current-session logs | Infer combat timing automatically |
| Compares two local Controller snapshots | Toggle Wi-Fi, disconnect the whole Mac, or restart ClashX |
| Requests one verified game-server flow to close | Use fixed ports, delays, or a “first connection” fallback |
| Refuses when identity is ambiguous or changed | Inject into the game, read cards, or play for you |

The point is not a more aggressive disconnect. It is controlled action: if it cannot prove the target, it does nothing.

## Download, development, and feedback

- Get published builds from [Releases](../../releases). An unsigned or unnotarized package is not a release-quality build.
- See [CONTRIBUTING.md](CONTRIBUTING.md) for local build and test instructions.
- Use [issue forms](../../issues/new/choose) for bugs/features and [SECURITY.md](SECURITY.md) for vulnerabilities.
- Read [research.md](specs/003-reliable-one-click-reconnect/research.md) and [plan.md](specs/003-reliable-one-click-reconnect/plan.md) for evidence and failure boundaries.

## Account and usage boundary

This is an independent project, not affiliated with or endorsed by Blizzard Entertainment. Intentional reconnecting may be interpreted as an unauthorized way to influence gameplay; no risk-free or official-support claim is made. Do not repeatedly test in tournaments, ranked play, or public games involving uninformed players.
