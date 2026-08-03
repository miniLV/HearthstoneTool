# Contributing to HS Quick Reconnect

Thanks for helping improve 炉石快连. This project is an independent macOS helper; please keep proposed changes manual-triggered, local-first, and fail-closed.

## Before opening an issue

- Search existing issues first.
- Do not include a Clash Controller `secret`, controller URL outside loopback, raw GameNetLogger content, connection IDs, or screenshots containing private data.
- State your macOS version, app version or commit, Controller client/version, and minimal reproduction steps.

## Local checks

```bash
xcodebuild \
  -project HearthstoneTool/HSQuickReconnect.xcodeproj \
  -scheme HSQuickReconnect \
  -destination 'platform=macOS' \
  -derivedDataPath /tmp/HSQuickReconnect-derived \
  CODE_SIGNING_ALLOWED=NO test
```

Keep pull requests focused. Do not weaken the validated connection-selection checks or add automatic triggering without a concrete, reviewed safety case.
