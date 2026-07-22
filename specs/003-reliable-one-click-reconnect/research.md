# Reliable one-click Hearthstone reconnect on macOS

**Access date:** 2026-07-22
**Scope:** broad, reproducible investigation of a macOS mechanism analogous to the Windows Hearthstone Tuanzi/HDT reconnect button. The desired effect is a bounded client resynchronization during Battlegrounds combat, not packet editing, memory modification, or a game-state change.

**Method.** I searched English and Chinese terms for Tuanzi/团子/拔线/reconnect/skip combat, inspected public source and issue histories for comparable tools, and read Apple Network Extension, firewall, man-page, and security material. Sources are labelled **官方/源码证实** (first-party or readable source), **用户实测** (the supplied repository/runtime observation), **社区一手报告** (a first-person or maintainer/community report), **推断** (reasoned but not directly documented), or **待实验** (must be measured). Web pages were accessed on the date above. No Hearthstone account, client, PF ruleset, route, or live connection was changed during this research.

## Executive conclusion

There is no source-backed, account-safe “proven winner” yet. The current repository's **1119/3724 + PF-anchor implementation is a failed baseline**, not evidence that every network method fails. Its port assumptions are not enough to identify the live combat session, and macOS PF stateful evaluation can leave an already-established connection untouched.

The strongest provisional candidate is a **user-space TCP interception layer with an explicit per-connection close API** (Mihomo/Clash TUN plus a process/connection filter), because public macOS projects report that it can enumerate Hearthstone flows and close one flow in user space, producing EOF while leaving other Hearthstone/Battle.net flows alive ([S5], [S6]). This is a project claim and source inspection, not an independent success rate; it must pass the runtime lab gate below. It also adds a TUN/system-helper dependency and does not establish that Blizzard permits the gameplay use.

There is a new **dependency/reproducibility blocker** before that candidate can be adopted: on 2026-07-22 the official `MetaCubeX/mihomo` repository's default branch displayed an unrelated Python/Pydantic Honkai: Star Rail project at commit `008b91b`, while the historical `v1.19.29` tag (commit `e26714a`) contains the Go mihomo core and the official API documents `DELETE /connections/:id` ([S28]). Do **not** run an unpinned `git clone` of the default branch. Any prototype must pin an audited Go-core tag/commit or official release asset, verify checksums/signatures, record the exact provenance, and explain the upstream/default-branch replacement before relying on Mihomo; TurboTavern and z2z63 inherit this dependency risk.

The supported-API fallback is a **Network Extension app/transparent proxy or content filter**, scoped to the Hearthstone application. Apple documents per-app routing, source-app metadata, TCP/UDP flow handling, and blocking existing flow data, but does not document a “close this existing flow and make the game take the clean reconnect branch” operation ([S10]–[S15]). This needs a prototype and crash/reconnect measurements before selection.

PF tuple rules, route blackholes, interface toggles, process suspension, raw RST injection, private/injection techniques, and global PF reload/flush are rejected as primary mechanisms. They either cannot guarantee an established-socket EOF, cannot isolate the game, are unsupported/private, or have unacceptable cleanup and account-risk properties.

## Failed baseline and anti-requirements

* **Supplied failure:** the current port-only PF anchor approach (`1119/3724`, with a PF anchor) frequently fails. Treat this as **用户实测**, not a hypothesis. Do not claim that either port is the current Battlegrounds match tuple, and do not claim a one-second hold is optimal.
* **Anti-requirement A — port identity:** historical Blizzard firewall tables list Hearthstone TCP/UDP 1119 and 3724, but those are service/firewall inclusion lists, not a current per-session endpoint map. The official support article that once carried the table is no longer a stable source; a Blizzard forum copy is retained only as historical context ([S27]).
* **Anti-requirement B — stateful PF:** OpenBSD PF documentation says that after a state is created, matching packets bypass later rule evaluation; Apple ships a fork and explicitly says PF is not an API. A new block rule therefore cannot be presumed to kill an existing state ([S9], [S23], [S24]).
* **Anti-requirement C — whole-network loss:** a reconnect UX that sees all network interfaces disappear may take the client's fail-fast/no-network path rather than the single-session reconnect path (**推断**, consistent with the project’s comparative reports in [S7]).
* **Anti-requirement D — broad collateral impact:** no approach may routinely interrupt Battle.net login/chat, Agent/update traffic, browsers, VPNs, or unrelated applications.
* **Anti-requirement E — unsafe reset:** no routine `pfctl -f /etc/pf.conf`, global rule/state flush, unbounded temporary rule, SIP weakening, game injection, unsigned opaque binary, or process kill may be part of the normal path.

## Verified Tuanzi prior art

### What is actually public

The Tuanzi maintainer’s 2021 post says the customized HDT adds a one-click disconnect, default F1, and a configurable trigger around roughly three seconds remaining; it claims the result is skipped and combat statistics remain available ([S1], **社区一手报告**). It does **not** publish the implementation, socket selector, protocol, RST/FIN method, or a current compatibility promise. Therefore the exact Tuanzi mechanism is **待实验/ unresolved**, not something to infer from the product name.

The closest readable Windows prior art is the open-source **HDT-Reconnector**, which is not Tuanzi itself. Its README says it manipulates game TCP connections instead of firewall rules, requires elevated Windows execution, supports VPNs/accelerators, and warns that repeated reconnects can crash the game ([S2], **源码证实**). `Reconnector.cs` calls Windows IP Helper `SetTcpEntry` with `MIB_TCP_STATE_DELETE_TCB`, filters rows by the Hearthstone process and requested remote address/port, and otherwise falls back to the most recently-created ESTABLISHED Hearthstone TCP row ([S3], **源码证实**). This establishes a plausible Windows pattern—**process-scoped deletion of one TCP control block**—but not Tuanzi’s private code or its exact target-selection policy.

Public maintainer/community evidence also shows drift and policy pressure: HDT-Reconnector is archived (2025-07-28), its latest release is 2023-06-04, and an open issue reports the reconnect button broken after Hearthstone patch 27.4 ([S2], [S29], **源码证实**). A PTT report says HDT added a comment that “Blizzard has kindly asked us to stop supporting this plugin”; this is an unverified community report, not an official Blizzard notice ([S22], **社区一手报告**).

### What must not be inferred

* Tuanzi is not proven to use PF, 1119, 3724, a fixed delay, RST, or a particular Windows API.
* A Windows process/table API does not transfer to macOS. Apple’s documented `close()` closes a descriptor in the calling process’s per-process descriptor table; it is not a supported cross-process close primitive ([S17], **官方/源码证实**).
* Tuanzi’s historical success does not establish that the same live endpoint or client branch still exists in the 2026 macOS client.

## Hearthstone runtime model: known versus unknown

### Known or strongly evidenced

* Blizzard’s public game page describes Battlegrounds as an eight-player mode with automatic battles and a recruit phase ([S19], **官方**).
* Blizzard’s September 2020 Battlegrounds party announcement explicitly describes parties larger than four becoming a **private Battlegrounds match for 5–8 players** ([S20], **官方**). This is a historically documented low-impact venue, but it is still a real service session, not a documented network sandbox or proof of current availability.
* Public source projects report a distinct combat-session TCP connection: their observations say the server has already computed the result, the client streams animation events, and closing only that connection causes a single-session reconnect that fetches current state ([S5], [S6], **源码证实 + 社区一手报告**). The same projects report that a whole-network outage follows a different, fail-fast path ([S6], [S7], **社区一手报告**).
* The z2z63 macOS implementation routes traffic through Clash TUN and uses Clash’s external controller; it requires process discovery (`find-process-mode: always`) to associate connections with Hearthstone ([S4], **源码证实**). The TurboTavern documentation further reports a combat connection whose `host` is empty because it is a pure-IP connection and whose port is variable on macOS; it filters by Hearthstone process path and `host == ""` before deleting one connection ([S6], **源码证实, unverified runtime claim**).

### Officially documented versus runtime-only

| Fact | Status and limitation |
|---|---|
| TCP/UDP 1119 and 3724 historically appear in Blizzard port tables | **官方历史/社区复制**; useful for firewall troubleshooting only, not proof of the live match tuple ([S27]). |
| Hearthstone’s current combat endpoint, hostname/IP, port, and region routing | **未知/待实验**; no current Blizzard protocol or socket map was found. |
| IPv4 versus IPv6 selection | **未知/待实验**; measure both families. |
| TCP versus UDP versus QUIC | **未知/待实验** for the current match session. Public projects currently report a TCP combat flow, but that is not an official guarantee ([S5], [S6]). |
| Battle.net desktop app, Agent/updater, and Hearthstone process separation | Separate processes are visible in public tooling, but the exact current socket ownership and shared services are **待实验**. Never equate a Battle.net port with the Battlegrounds socket. |
| Reconnect timing and delay | **待实验**. The Tuanzi “about three seconds remaining” is a user setting/report, not an optimal 1-second constant ([S1]). |

## macOS mechanism deep dive

### PF anchors and state handling

Apple’s TN3165 states that macOS implements BSD Packet Filter but that **Packet Filter is not API**; it points developers to `pfctl`/`pf.conf` man pages and says a packet-filter product should use a Network Extension packet-filter provider instead ([S9], **官方**). OpenBSD’s current manuals document named anchors, `quick`, stateful filtering, `return-rst`, state-table flushing, and `pfctl -a` operations ([S23], [S24], **源码/文档证实 for OpenBSD only**). Those manuals are not proof of the current Apple fork; use them to define what must be verified against the local macOS man page and runtime.

The supplied macOS observation that `/etc/pf.conf` references `com.apple/*`, and that established packets bypass rule evaluation, is **用户实测**. It explains why adding a tuple rule after a connection is established can have no effect. A safe experiment would need to load only a private named anchor already reachable from the main ruleset, explicitly test state creation/deletion for both `inet` and `inet6`, and record every pre-existing PF token/rule/state. A routine main-ruleset reload or `-F all` is rejected because it can remove Apple/other applications’ rules and state.

**Selective state kill:** OpenBSD documents `pfctl -k` key-based state killing, but Apple-fork support and exact tuple matching must be checked on the target macOS; even if supported, a state kill is a kernel reset rather than a proven clean EOF in Hearthstone’s desired branch (**待实验**). PF cannot discover “the combat socket” from a process path by itself. Score: low for this task.

### Network Extension: supported API, but not a drop-in reconnect primitive

Apple’s deployment note says most macOS Network Extension providers can be app extensions or system extensions; direct distribution generally needs Developer ID signing, while content filters and packet filters on macOS are system-extension products ([S10], **官方**). The entitlement documentation lists `app-proxy-provider`, `content-filter-provider`, `packet-tunnel-provider`, and `*-systemextension` variants and requires the Network Extension entitlement for direct distribution ([S11], **官方**). App proxy providers receive per-flow TCP and UDP objects and require that entitlement ([S12], **官方**). Per-app VPN/app-proxy routing is configured through app rules/MDM details and generally requires the VPN to be connected before the app communicates ([S13], **官方**).

* **NEAppProxyProvider / NETransparentProxyProvider:** good isolation candidate: route only Hearthstone and handle TCP/UDP in user space. Apple documents flow acceptance/rejection and network rules, but not a public API to enumerate an already-established arbitrary flow later and close it to guarantee a game-level EOF/reconnect branch ([S12], [S14], **推断; prototype required**).
* **NEFilterDataProvider / NEFilterPacketProvider:** Apple documents source-app identifiers/audit tokens on flows and verdicts that can drop all subsequent data for an existing flow; packet providers can decide allow/block/delay ([S15], [S16], **官方**). A drop verdict is not documented as a FIN/EOF, so Hearthstone may see a timeout or generic disconnect rather than the single-session branch. Content-filter extensions are heavily sandboxed and cannot export observed content ([S16], **官方**).
* **NEPacketTunnelProvider:** supported for IP tunnelling and per-app routing, but Apple says it operates at IP layer and does not receive the flow/application metadata needed for proxying or content filtering; use a flow-oriented proxy/filter when process isolation is required ([S13], [S14], **官方**).
* **Distribution/maintenance:** entitlement approval, system-extension lifecycle, user consent, code signing, and OS-version changes are material risks. They are safer than PF from Apple’s supportability perspective, but more complex than a local proxy and not proven to provide clean per-connection close.

Apple’s WWDC25 Network Extension guidance explicitly recommends Network Extension for VPNs, says building a VPN with other methods is highly discouraged, and advises avoiding PF or direct routing-table changes because they can clash with system/other-app rules ([S14], **官方**). This is a strong supportability reason to keep PF/route hacks as rejected fallbacks, not a proof that NE will produce the desired Hearthstone behavior.

### User-space local proxy/TUN (Mihomo/Clash)

The strongest prior art is not a Blizzard integration but a readable open-source architecture. z2z63’s README says Clash TUN takes over Hearthstone traffic, `find-process-mode: always` supplies process ownership, and the external controller terminates the game connection without changing PF or the routing table ([S4], **源码证实**). TurboTavern documents the same design in more detail: list `/connections`, filter by Hearthstone process metadata and an empty host field, then `DELETE /connections/{id}` so Mihomo closes one user-space socket ([S5], [S6], **源码证实**). Its macOS setup requires Mihomo Party, a TUN interface, a local controller, process discovery, and Accessibility/Local Network permission; it has been tested on macOS 14+/Sequoia according to its README ([S8], **源码证实**).

**Supply-chain/reproducibility stop:** as of the access date, the official [MetaCubeX/mihomo default repository](https://github.com/MetaCubeX/mihomo) resolves to an unrelated Python project, while [tag `v1.19.29`](https://github.com/MetaCubeX/mihomo/tree/v1.19.29) and [commit `e26714a`](https://github.com/MetaCubeX/mihomo/tree/e26714a) contain the Go core and the [official API documentation](https://wiki.metacubex.one/en/api/) defines `DELETE /connections/:id` ([S28]). This mismatch is a dependency blocker, not a cosmetic version note. Pin an audited Go tag/commit or release asset; verify SHA-256 and any available signature; vendor/record the commit; and investigate the canonical upstream/default-branch replacement before implementation. Do not blindly clone `main`. Any candidate built on Mihomo Party/Clash must carry this gate.

Advantages: process/flow isolation, no global PF reload, explicit observability, support for TCP and UDP flow tables, reversible by deleting one controller connection, and a clean candidate for endpoint dynamics. Limitations: still depends on a third-party core and its API, TUN/system-helper lifecycle, process-path and host heuristics, possible IPv6/QUIC gaps, and a public project’s unverified success claims. “Clean EOF” is a Mihomo implementation behavior, not an Apple or Blizzard contract. This is the **provisional primary candidate**, pending black-box tests.

### Route blackhole / interface toggle / process suspension

* A route blackhole or default-route change is system-wide or route-scope, not process-scope; it can leave an established TCP state alive until retransmission/timeout and cannot guarantee an EOF (**推断; measure only in a disposable lab**). Apple specifically warns against direct routing-table changes for VPN apps ([S14]).
* Toggling Wi-Fi, cellular, or all interfaces changes connectivity for every application and may trigger a whole-network client path; it fails isolation and cleanup requirements (**推断**, consistent with [S7]).
* `SIGSTOP`/process suspension stops a process; Apple’s signal man page defines it as “stop process,” not close sockets ([S25]). It cannot itself produce the desired reconnect event and can leave stale state; process termination is even broader and unsafe.

### Application Firewall

Apple’s built-in firewall documentation describes protecting the Mac from unwanted **incoming** connections and per-app allow/deny decisions; its options cover incoming apps/services, not a supported per-process outbound established-flow reset ([S30], **官方**). It is therefore not a viable replacement for Tuanzi’s outbound, single-connection operation.

### Raw RST injection, private APIs, injection, and SIP weakening

Raw packet/RST injection is sequence/window-sensitive and may be rejected by TCP challenge-ACK behavior; there is no Apple-supported API that promises the desired client branch (**推断; reject without a dedicated lab protocol**). Process injection, private kernel/socket APIs, and SIP weakening violate the requested safety boundary and are not distribution-safe. They receive no implementation credit even if a one-off experiment succeeds.

## Candidate comparison matrix

Scores are 0 (fails requirement), 1 (poor), 3 (conditional), 5 (strong). A score is a research assessment, not a measured success rate. “Established efficacy” means ability to make the already-established target session produce a prompt, bounded client-visible reset; it does not mean a server-side ban or account safety.

| Candidate | Established-connection efficacy | Game-only isolation | Endpoint dynamics | TCP/UDP/QUIC | IPv4/v6 | Latency/jitter | Reliability | Reversibility/crash cleanup | Privilege | Supported API | OS drift | Battle.net/other-app effect | Complexity/distribution | Observability | Terms risk |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Mihomo/Clash TUN + process-filtered connection DELETE | 4* | 4 | 4 | 3* | 4* | 4* | 4* | 4 | 3 | 2 | 3 | 4 | 2 | 5 | 1 |
| NE transparent/app proxy, per-app flow close prototype | 3* | 5 | 4 | 4 | 4 | 4* | 3* | 4 | 2 | 5 | 4 | 5 | 2 | 4 | 1 |
| NE content filter verdict on existing flow | 2* | 4 | 4 | 4 | 4 | 3 | 2* | 4 | 2 | 5 | 4 | 5 | 2 | 4 | 1 |
| PF tuple anchor + selective state handling | 1 (failed baseline) | 2 | 1 | 2 | 2 | 3 | 1 | 1 | 1 | 1 (not API) | 1 | 2 | 3 | 3 | 1 |
| Route blackhole | 1 | 1 | 2 | 4 | 4 | 1 | 1 | 1 | 1 | 1 | 1 | 1 | 3 | 2 | 1 |
| Interface toggle / airplane-style loss | 1 | 0 | 2 | 4 | 4 | 1 | 1 | 2 | 1 | 2 | 2 | 0 | 4 | 2 | 1 |
| Process suspend | 0 | 5 | 5 | 5 | 5 | 1 | 0 | 1 | 2 | 2 | 2 | 5 | 5 | 2 | 1 |
| Raw RST/injection/private socket control | 2* | 3 | 3 | 2 | 2 | 2 | 1* | 1 | 0 | 0 | 0 | 4 | 0 | 2 | 0 |

`*` = **待实验**; these are architectural estimates, not verified results. The Mihomo row also carries the S28 supply-chain gate: the score assumes a pinned, audited Go-core build, not the current default branch. Terms risk is not a legal opinion: every candidate that intentionally reconnects to gain shop time has non-trivial risk even when it does not read memory or alter packets.

## Recommended shortlist, fallback, and rejected approaches

1. **Shortlist A (primary prototype, dependency-gated):** a **pinned, audited Go-core Mihomo/Clash TUN** build (never the default `main` branch), direct routing, process-path filtering, and one controller `DELETE` only after a black-box snapshot identifies the combat socket. Require release/commit checksum or signature verification, a recorded provenance manifest, a dry-run list, an explicit candidate ID, a one-shot close, automatic controller/TUN cleanup, and a visible audit log. If provenance cannot be verified, do not prototype this candidate.
2. **Shortlist B (supported-API prototype):** NETransparentProxyProvider or NEAppProxyProvider scoped to the signed Hearthstone app. First prove that a retained flow can be closed and that the client takes the desired branch; if it only drops/pauses, classify it as a generic disconnect and do not ship it as “reconnect.”
3. **Fallback for observation only:** NEFilterDataProvider to identify flows by source-app audit token and test drop verdicts without claiming clean EOF. This may be useful for telemetry, not necessarily the final reset.
4. **Rejected:** port-only PF; routine main PF reload/flush; route blackhole; global interface toggle; process suspend/kill; raw RST injection; SIP weakening; game-memory or code injection; private/undocumented APIs without a safe supported fallback; and opaque unsigned binaries. These fail one or more of isolation, established-flow semantics, cleanup, supportability, or policy requirements.

## Testing venue and Terms/account-risk boundary

Blizzard’s 2020 patch notes documented private Battlegrounds matches for 5–8 players ([S20]); if the current client still exposes that historical mode, a private lobby with consenting participants is the least harmful representative venue. The patch note does **not** establish current availability, a sandbox, or permission for deliberate reconnecting. First use menu/login and local synthetic sockets to validate discovery and cleanup. I found no current Blizzard-documented sandbox, offline Battlegrounds server, or test realm that exercises the live reconnect protocol; **none is documented**. A private match remains a live service session and is not a policy exemption.

Blizzard’s current US EULA says it may suspend/revoke access for violating license limitations, prohibits unauthorized methods that influence/facilitate gameplay or exploit bugs, prohibits code/software that changes or facilitates gameplay, prohibits intercepting/redirecting Blizzard protocols, and lists deliberate inactivity or disconnecting as disruptive conduct ([S18], §§1.B.3, 1.B.8–1.B.11). The EULA also permits detection/response to unauthorized third-party software ([S18]). These clauses do not specifically adjudicate a local reconnect helper, so the correct conclusion is **technical feasibility ≠ Blizzard permission or account safety**. Do not test on a valuable/ranked account; do not distribute or advertise a gameplay-advantage tool without obtaining current written Blizzard guidance.

## What must be measured before selecting a mechanism

1. **Per-phase socket census:** at login, lobby, hero selection, recruit, combat start, mid-combat, and post-combat, record process path/PID, local and remote 4/6-tuples, protocol, state, DNS name (if any), bytes, creation time, and whether the endpoint is direct IP. Include Battle.net/Agent rows.
2. **Session identity:** determine whether the combat flow is always TCP, whether a UDP or QUIC flow is also required, whether the port is stable, and whether the connection is IPv4 or IPv6 by region/network. Never use 1119/3724 as a selector until the capture proves it.
3. **Trigger semantics:** for each candidate, record time from action to local FIN/EOF/RST/timeout, Hearthstone UI state, reconnect request, new endpoint, elapsed time to recruit phase, and whether other flows remain alive. Test trigger offsets as a measured variable; do not hard-code one second.
4. **Reliability and collateral:** at least 30 repetitions per candidate across macOS 14–26 test machines where available, Intel/Apple silicon, IPv4-only/dual-stack, multiple regions, Wi-Fi/Ethernet, and normal VPN/accelerator conditions. Track success, fail-fast/menu, hang, crash, duplicate session, and lost turn.
5. **Cleanup/crash recovery:** kill the helper at every stage; verify no stale TUN route, proxy process, PF anchor/rule/state, launch agent, or altered DNS remains. Verify browser, Battle.net chat/login, updates, and unrelated apps throughout.
6. **Observability:** preserve timestamped connection snapshots and mechanism logs, but do not capture or upload packet contents, credentials, or account identifiers. A candidate is not releasable without an unambiguous “no target flow found” result.

## Claim/source ledger

| ID | Claim | Direct source | Owner/type; publication/update | macOS applicability | Confidence and limitation |
|---|---|---|---|---|---|
| S1 | Tuanzi post advertises configurable one-click disconnect around the end of combat and skipped animation | [TapTap maintainer post](https://www.taptap.cn/moment/161409421765771918) | Tuanzi maintainer/community; modified 2021-08-18 | Indirect | Medium for historical feature; no source/mechanism and not current compatibility |
| S2 | HDT-Reconnector manipulates TCP instead of firewall, needs admin, warns of crashes; archived and old release | [HDT-Reconnector README](https://github.com/haoruan/HDT-Reconnector) | Maintainer source; archived 2025-07-28; latest release 2023-06-04 | Windows only | High for this repository’s claims; not Tuanzi and not macOS |
| S3 | Windows implementation calls `SetTcpEntry(...DELETE_TCB)`, filters Hearthstone rows and falls back to latest ESTABLISHED row | [Reconnector.cs](https://github.com/haoruan/HDT-Reconnector/blob/main/HDT-Reconnector/Reconnector.cs) | Public source; repository archived 2025 | Windows only | High for code; does not prove Tuanzi uses it |
| S4 | z2z63 macOS tool uses Clash TUN/external controller, process discovery, and connection termination | [hearthstone_skipper README](https://github.com/z2z63/hearthstone_skipper) | Maintainer source; latest release shown 2026-05-24 | macOS-specific project | High for source/claimed design; success claims are not independent tests |
| S5 | TurboTavern claims Mihomo/Clash TUN and per-connection delete skip animation; open source GPL-3.0 | [TurboTavern README](https://github.com/mjsaber/turbotavern) | Maintainer source; repository accessed 2026-07-22 | macOS/Android project | Medium-high for implementation description; no independent audit or stable packaged release |
| S6 | Combat flow is reported as one TCP socket, process-filtered, pure-IP/empty-host, variable-port on macOS; DELETE gives EOF | [TurboTavern how-it-works](https://github.com/mjsaber/turbotavern/blob/master/docs/how-it-works.md) | Maintainer technical note; 2026 repository | macOS claim | Medium; runtime observation by project, not Blizzard documentation |
| S7 | Whole-network loss, RST injection, killing all/1119 flows, and other paths reportedly fail or crash; single clean flow close reportedly works | [TurboTavern failed paths](https://github.com/mjsaber/turbotavern/blob/master/docs/failed-paths.md) | Maintainer test log; 2026 repository | macOS/Android project | Medium; small project-specific sample, not independently reproduced |
| S8 | macOS setup needs Mihomo Party TUN, controller, process discovery and user permissions | [TurboTavern macOS setup](https://github.com/mjsaber/turbotavern/blob/master/mac/README.md) | Maintainer source; 2026 | macOS | High for setup requirements; compatibility limited to stated test range |
| S9 | PF exists on macOS but is not an API; Apple directs packet-filter products to Network Extension | [Apple TN3165](https://developer.apple.com/documentation/technotes/tn3165-packet-filter-is-not-api) | Apple Developer Technical Note; 2023-11-06 (page current) | macOS | High; JS-rendered page, claim visible in Apple search/docs metadata |
| S10 | NE provider packaging, system-extension/direct-distribution and per-app restrictions | [Apple TN3134](https://developer.apple.com/documentation/technotes/tn3134-network-extension-provider-deployment) | Apple Developer Technical Note; revised 2025-08-19 | macOS | High; entitlement/distribution details may evolve |
| S11 | Network Extension entitlement values and Developer ID `-systemextension` variants | [Apple Network Extension entitlement](https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.developer.networking.networkextension) | Apple Developer Documentation; current | macOS | High; account approval still required |
| S12 | App proxy receives TCP/UDP flow objects and requires entitlement | [Apple NEAppProxyProvider](https://developer.apple.com/documentation/networkextension/neappproxyprovider) | Apple Developer Documentation; current | macOS | High; no promise of later arbitrary-flow close |
| S13 | Per-app VPN/app-proxy routing uses app rules and generally needs connected VPN | [Apple routing VPN traffic](https://developer.apple.com/documentation/networkextension/routing-your-vpn-network-traffic) | Apple Developer Documentation; current | macOS | High; managed-device caveats matter |
| S14 | Apple recommends Network Extension and warns against PF/direct route edits; packet tunnel is IP-layer only | [WWDC25 Network Extension session](https://developer.apple.com/videos/play/wwdc2025/234/) | Apple; WWDC25, 2025 | macOS 26+ guidance, broader principle | High; video/session guidance, not a reconnect guarantee |
| S15 | NEFilterFlow exposes source app identifiers/audit tokens; data verdicts can drop current and subsequent flow data | [Apple NEFilterFlow](https://developer.apple.com/documentation/networkextension/nefilterflow) and [NEFilterDataProvider](https://developer.apple.com/documentation/networkextension/NEFilterDataProvider) | Apple Developer Documentation; current | macOS | High; drop is not documented as FIN/EOF |
| S16 | Filter providers can allow/block/delay TCP/UDP/IP packets and are sandboxed | [Apple NEFilterPacketProvider](https://developer.apple.com/documentation/networkextension/nefilterpacketprovider) and [NEFilterProvider](https://developer.apple.com/documentation/networkextension/nefilterprovider) | Apple Developer Documentation; current | macOS | High; flow lifecycle/reconnect branch remains unknown |
| S17 | `close()` deletes a descriptor from the calling process’s per-process table | [Apple close(2) man page](https://developer.apple.com/library/archive/documentation/System/Conceptual/ManPages_iPhoneOS/man2/close.2.html) | Apple archived man page; historical | Darwin/macOS semantics | High for POSIX semantics; does not enumerate a supported cross-process close |
| S18 | EULA prohibits unauthorized gameplay-facilitating cheats/software, protocol interception/redirection, and deliberate disconnecting; sanctions/detection possible | [Blizzard US EULA](https://www.blizzard.com/en-us/legal/08b946df-660a-40e4-a072-1fbde65173b1/blizzard-end-user-license-agreement) | Blizzard Legal; current page accessed 2026-07-22 | Platform-wide | High for text; application to this tool is legal/policy interpretation |
| S19 | Official site describes Battlegrounds as eight-player automatic battles/recruit mode | [Hearthstone official site](https://hearthstone.blizzard.com/en-us) | Blizzard; current | Game behavior context | High; no network protocol detail |
| S20 | Private Battlegrounds match for 5–8 players documented in a September 2020 Blizzard announcement | [Who Dares Enter the Forbidden Library!?](https://news.blizzard.com/en-us/article/23509389/who-dares-enter-the-forbidden-library) | Blizzard News; 2020-09-08 | Historical live-service venue | High historically; current availability must be checked in client |
| S21 | Current official support recommends reconnect/network troubleshooting, not a sandbox/test realm | [Hearthstone mobile connection support](https://us.support.blizzard.com/en/article/18238) | Blizzard Support; updated 2026 | General | Medium; mobile article and absence-of-documentation cannot prove nonexistence |
| S22 | Community reports Blizzard asked HDT to stop supporting Reconnector | [PTT report](https://www.ptt.cc/bbs/Hearthstone/M.1695297948.A.119.html) | Community first-hand/second-hand; 2023-09-21 | Policy signal only | Low-medium; no official Blizzard confirmation |
| S23 | PF anchors, state flushing and `pfctl -a` semantics | [OpenBSD pfctl(8)](https://man.openbsd.org/pfctl) | OpenBSD manual; current | Not proof of Apple fork | High for OpenBSD; low-medium transferability |
| S24 | Stateful PF packets can bypass later rule evaluation; `return-rst` and state behavior | [OpenBSD pf.conf(5)](https://man.openbsd.org/OpenBSD-7.4/man5/pf.conf.5) | OpenBSD manual; 2023 | Not proof of Apple fork | High for OpenBSD; Apple-fork caveat required |
| S25 | SIGSTOP stops a process rather than closing a socket | [Apple sigaction(2) man page](https://developer.apple.com/library/archive/documentation/System/Conceptual/ManPages_iPhoneOS/man2/sigaction.2.html) | Apple archived man page; historical | Darwin/macOS semantics | High for signal semantics; effect on Hearthstone branch is inference |
| S26 | XNU is Apple’s public Darwin kernel source, but PF userland/fork may differ | [Apple OSS XNU](https://github.com/apple-oss-distributions/xnu) | Apple OSS; current releases | macOS kernel context | High for provenance; does not expose all current PF userland behavior |
| S27 | Historical Blizzard forum copy lists Hearthstone 1119/3724 TCP+UDP and Battle.net ports | [Blizzard technical-support forum copy](https://eu.forums.blizzard.com/en/wow/t/can-anyone-share-wows-ports/155203) | Blizzard community forum; 2020-05-30 | Historical only | Medium for historical port list; not current match tuple |
| S28 | Current MetaCubeX/mihomo default branch displays an unrelated Python project, while Go-core tag `v1.19.29`/commit `e26714a` and the API docs provide `/connections/{id}` close semantics | [default repository](https://github.com/MetaCubeX/mihomo), [Go tag v1.19.29](https://github.com/MetaCubeX/mihomo/tree/v1.19.29), [commit e26714a](https://github.com/MetaCubeX/mihomo/tree/e26714a), [API docs](https://wiki.metacubex.one/en/api/) | MetaCubeX GitHub/API docs; live repository/tag state accessed 2026-07-22 | macOS core dependency | High for observed repository/tag/API state; upstream history/default-branch replacement is unexplained, so pin and verify a release before use |
| S29 | A user reported HDT-Reconnector broken after Hearthstone patch 27.4 | [HDT-Reconnector issue #23](https://github.com/haoruan/HDT-Reconnector/issues/23) | GitHub user issue; opened 2023-09-20 | Windows only | Medium for the reported regression; not a controlled reproduction |
| S30 | The built-in macOS firewall controls unwanted incoming connections, including per-app incoming rules | [Change Firewall settings on Mac](https://support.apple.com/guide/mac-help/change-firewall-settings-on-mac-mh11783/mac) | Apple Support; current page accessed 2026-07-22 | macOS | High for documented scope; it does not supply an outbound established-flow close API |

## Search coverage and unresolved questions

**Query themes/source families:**

* English: `Hearthstone Tuanzi reconnect source`, `HDT Reconnector SetTcpEntry`, `Battlegrounds skip combat disconnect`, `Hearthstone combat socket`, `macOS PF established state anchor`, `Network Extension app proxy existing flow close`, `NEFilterDataProvider drop existing flow`, `Apple PF not API`, `Hearthstone EULA disconnect exploit`, `private Battlegrounds match`.
* Chinese: `炉石团子 一键拔线 原理`, `炉石传说 拔线 TCP`, `酒馆战棋 跳过战斗动画`, `断线重连 macOS`, `HDT-Reconnector`, `炉石 27.4 拔线`.
* Source families: Apple Developer/Support/man pages and WWDC; Blizzard Legal/News/Support; public GitHub source, issues, releases and READMEs; maintainer posts; Blizzard forums/PTT/Bilibili/TapTap first-hand reports.

**Unresolved:**

1. What exact executable/library and control-block operation does Windows Tuanzi ship today? Public Tuanzi material does not answer this.
2. Which current Hearthstone process owns the combat flow on macOS, and how are Battle.net/Agent sockets separated?
3. Is the combat session always TCP, or can current regions/builds use UDP/QUIC or a second coordination flow?
4. Does the current client use IPv6, and does the relevant flow change port/endpoint during combat or reconnect?
5. Does macOS 26’s Apple PF accept the needed per-anchor state operations, and what is the exact safe token lifecycle? OpenBSD manuals cannot answer this.
6. Can an NE app/transparent proxy close a retained flow with a deterministic FIN/EOF visible to Hearthstone, rather than merely drop/pause it?
7. Are Mihomo’s process metadata and `/connections/{id}` semantics stable across current Mihomo/Mihomo Party releases, dual-stack flows, and QUIC?
8. What are the crash, hang, lost-turn, and reconnect-success rates over a statistically useful matrix of phases, network conditions, regions, OS versions, and repeated uses?
9. Has Blizzard provided any current written permission or safe testing venue for deliberate reconnecting to gain Battlegrounds shop time? No such permission or sandbox was found.
10. What is the canonical MetaCubeX/Mihomo upstream after the default-branch replacement, and which Go-core release assets have trustworthy checksums/signatures? Until answered, the Mihomo/Clash shortlist is dependency-blocked.
