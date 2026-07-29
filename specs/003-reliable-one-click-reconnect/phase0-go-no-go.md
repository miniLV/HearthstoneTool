# Phase 0 Go / No-Go Record

Status: **not yet approved**

This record is required before enabling a path that closes any game flow.

## A. Packaging and approval

- [ ] Network Extension App ID and `app-proxy-provider` profile issued by the Apple team.
- [ ] `HearthstoneNativeFlowExtension.appex` is signed and embedded in the host app.
- [ ] Fresh-install system approval completed.
- [ ] Provider starts and reports its version through the private App Group mailbox.

## B. One-to-one flow correlation

For each of at least three fresh Hearthstone sessions, attach redacted evidence that all values refer to the same current session:

| Session | Current GameNetLogger record | Canonical remote endpoint | Source signing identifier | Extension flow ID | Result |
| --- | --- | --- | --- | --- | --- |
| 1 | pending | pending | pending | pending | pending |
| 2 | pending | pending | pending | pending | pending |
| 3 | pending | pending | pending | pending | pending |

Required result: exactly one candidate selected by `FlowSelectionPolicy`; ambiguous, missing, non-relaying, or identity-mismatched flows must be refused without closing anything.

## C. Scope and non-game impact

- [ ] Document the actual transparent-proxy network rules used in the test.
- [ ] Confirm unrelated browser, video call, and local-network traffic remains unaffected.
- [ ] If capturing broad traffic is unavoidable, stop here and revisit the product/ADR rather than ship broad interception silently.

## D. Reconnect behavior

- [ ] Send one expiring `prepare` mailbox command.
- [ ] Extension echoes a matching evidence fingerprint and exactly one candidate.
- [ ] Send `commit`; extension closes only the already selected flow and reports the result.
- [ ] Confirm no retry, fallback selection, or automatic trigger is present.

Approval requires a named reviewer and all checkboxes above. Until then, the app remains in safe-refusal mode.
