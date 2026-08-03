# 炉石快连

> macOS 酒馆战棋手动一键重连工具：在你确认时机后，跳过目标战斗动画，把时间还给下一回合。

**Windows 有炉石团子和 HDT 生态；Mac 玩家往往只能自己配 Little Snitch 规则、跑脚本，或手动退出再打开炉石。** 炉石快连把这一步收敛为一个原生 macOS 面板：你手动点击一次，它只关闭经过核验的那条游戏服连接，让炉石自行重连。

当亡灵、野兽、元素或海盗把战斗动画拉得很长时，真正的敌人不是操作，而是“猪脑过载”——下一回合还没想明白，酒馆时间已经快结束。这个项目不试图自动替你做决定；它只在你主动触发时，尽量把重复的观战时间换成下一回合的操作时间。

| 适合谁 | 不适合谁 |
| --- | --- |
| 使用 macOS 玩酒馆战棋、已在本机运行 ClashX / ClashX Pro 或兼容 Controller 的玩家 | Windows、没有本地 Clash-compatible Controller、希望自动触发，或需要“无风险保证”的用户 |
| 愿意自己确认战斗时机，并手动按下按钮或全局快捷键 | 希望工具替你判断战斗阶段、切断整机网络、关闭 Wi-Fi 或注入游戏的用户 |

## 60 秒上手

1. 在 ClashX / ClashX Pro 的配置中启用 loopback `external-controller`、`secret`、`find-process-mode: always` 和覆盖炉石流量的 TUN；示例见下方配置。
2. 打开 **炉石快连**，点击齿轮，填入同一个 Controller 地址和 `secret`，然后点“测试 Controller”。
3. 进入酒馆战棋；当你自己确认要跳过本次战斗动画时，点击“跳过战斗动画”或使用你设置的全局快捷键。

没有 Controller、没有唯一游戏服候选、日志证据变化，或连接身份无法稳定核验时，应用会拒绝执行——这是保护行为，不是按钮失灵。

## 为什么是“快连”而不是“拔线”

“一键拔线”是玩家熟悉的说法，但本工具不拔整机网线：它不会关闭 Wi-Fi、重启 ClashX 或关闭全部连接。它仅在本场日志和两次 Controller 快照一致时，请求关闭一条经过验证的游戏服连接；客户端随后自行重连。这个区别决定了它比固定端口、固定等待时间或“关第一条连接”的做法更可控。

它不再使用 PF、固定端口或定时断开网络。应用先从**本次炉石进程启动后创建的** `GameNetLogger.log` 读取当前游戏服端点，再用这个 IP 与端口连续核对两次 Clash-compatible controller 快照；只有两份日志证据和两次连接身份都稳定且唯一匹配时，才关闭该连接一次，让客户端自行重连。

> **前置依赖：** 本工具不是独立断网工具。使用前必须安装并运行 ClashX / ClashX Pro，或其他兼容 Clash Controller 的客户端；还必须启用本地 Controller、配置 secret，并开启覆盖炉石流量的 TUN。只下载本 app 不会生效。

> 本机已验证：在 ClashX Controller 接管炉石流量的前提下，工具能定位并关闭一条经过验证的游戏服连接，炉石客户端会进入重连；实测可跳过目标战斗动画。它不是官方功能，也不保证每次都得到相同效果或没有账号风险。

[English](README_EN.md)

## 下载与安装

从 [Releases](../../releases) 下载最新的 `.dmg` 或 `.zip`，把 `HSQuickReconnect.app` 拖到“应用程序”后打开。

发布版使用 Developer ID 签名并经过 Apple 公证；正常情况下双击即可打开。不要关闭整机 Gatekeeper，也不要执行来源不明的安装脚本。

## 安全特性

- controller 地址只能是带端口的 `127.0.0.1`、`localhost` 或 `::1`，不允许远程地址。
- controller secret 只保存在 macOS 钥匙串，不写日志。
- 不保存管理员密码，不执行 `sudo`，不调用 `pfctl`，不切换 Wi-Fi。
- 不使用 `1119/3724`、固定 IP、固定等待时间或“关闭全部连接”兜底。
- 不解析玩家、卡牌或战斗阶段；日志中的原始 IP、连接 ID、game/client/spectate 字段不会进入应用日志。
- 本次启动日志无法证明、目标缺失、候选不唯一、两份证据或两次快照变化、返回异常时，直接拒绝操作。

## 系统要求

- macOS 15.1 或更高版本。
- 一个由你自行取得并确认可信的 Clash/Mihomo-compatible 核心或客户端。
- 该核心已接管 Hearthstone 流量，并提供 Clash-compatible HTTP controller API。

应用不会下载、安装、更新或管理代理核心。截至 2026-07-22，`MetaCubeX/mihomo` 默认分支与历史 Go Core 标签内容不一致；来源问题澄清前，不要无固定版本地克隆并以高权限运行其默认分支。

## 一次性设置：ClashX Controller

在 ClashX / ClashX Pro 使用的 Clash-compatible 配置中启用以下能力。常见配置文件为 `~/.config/clash/config.yaml`，但以你的客户端实际配置位置为准：

```yaml
external-controller: 127.0.0.1:53378 # 示例；使用你自己的实际监听端口
secret: "请使用随机且足够长的本地密钥"
find-process-mode: always
tun:
  enable: true
```

同时确保：

1. controller 只监听 loopback，不开放到局域网。
2. Hearthstone 流量确实经过 TUN。
3. 建议 Hearthstone 使用 `DIRECT` 以避免额外延迟；选择器按连接 ID 工作，不强制路由名称，诊断日志会标记 `direct` 或 `proxied`。
4. 保留你原有客户端的 DNS、路由和代理配置，不要用上面的片段覆盖完整配置。

保存配置并重启 ClashX 后，确认其 Controller 已监听在配置的 loopback 地址。不要填写 `0.0.0.0`、局域网 IP 或公网 IP；本工具也会拒绝这些地址。

## 使用炉石快连

1. 打开炉石快连，点击主面板右上角齿轮。
2. 在“本地控制器设置”中填写 `external-controller` 的地址和相同的 `secret`：例如配置为 `127.0.0.1:53378` 时，填 `127.0.0.1:53378` 即可，`http://` 可省略。
3. 点击“保存”，再点击“测试 Controller”。成功后会显示版本和连接数；若出现 `Unauthorized`，通常是 secret 不一致；若 `Connection refused`，通常是端口填错或 ClashX 尚未重启。
4. 启动炉石并进入酒馆战棋，在你确认需要跳过战斗动画时，建议先点击“检查游戏服连接”。它必须显示唯一游戏服候选。
5. 点击主按钮“跳过战斗动画”，或使用设置页配置的全局快捷键。工具会再次核验两次日志和两次 Controller 快照，随后仅关闭该条连接一次。

效果是炉石仅对该游戏服连接重连，不是整机断网、关闭 Wi‑Fi 或重启 ClashX。正常情况下可缩短或跳过目标战斗动画；如果日志、连接或时机无法验证，工具会拒绝执行，属于预期保护行为。

## 面板与设置

- 主面板右上角的齿轮会打开一个可移动的原生 macOS 设置窗口。
- “保持主面板悬浮在最前”默认开启；关闭后主面板会变为普通窗口，方便截图和录屏。这个选择会保存在本机。
- 设置页把 Controller 地址、密钥、连接诊断和全局快捷键放在同一个页面；Controller 请求失败时会在页面内提示原因。

## 选择规则

当前版本只有一条选择路径，没有“猜第一条连接”的兜底：

- `GameNetLogger.log` 的创建与修改时间都不得早于当前炉石进程启动时间，也不得晚于本机当前时间超过 2 秒；多个同样新的日志会拒绝操作。
- 只解析最后一条 `Network.GotoGameServe() - address=` 的 IP 与端口；`3724` 是当前历史对局的观测值，不是硬编码条件。
- 进程路径以 `/Hearthstone.app/Contents/MacOS/Hearthstone` 结尾；仅当路径缺失时，才接受精确进程名 `Hearthstone`。
- `network` 为 TCP。
- `host` 为空，来源/目标 IP、端口和连接 ID 都合法，目标端点与本场日志完全一致。
- 执行顺序固定为“日志证据 E1 → 快照 C1 → 日志证据 E2 → 快照 C2”；两次端点、连接 ID 和不可变连接身份必须一致。
- 字节计数、开始时间、代理链和规则等可变观测值不参与身份比较。

本机 2026-07-04 的三场真实酒馆战棋历史日志都在连接游戏服前记录了明确端点，端口均为 `3724`。工具读取实际记录值而不是依赖该端口。若当前炉石版本不再记录这一证据，应用会拒绝操作；不要放宽成“关闭第一条炉石连接”。

## 构建与测试

```bash
xcodebuild \
  -project HearthstoneTool/HSQuickReconnect.xcodeproj \
  -scheme HSQuickReconnect \
  -configuration Debug \
  -destination 'platform=macOS' \
  -derivedDataPath /tmp/HSQuickReconnect-derived \
  CODE_SIGNING_ALLOWED=NO build
```

## 发布新版本

向 GitHub 推送 `v*` tag 会自动构建 Release app，并创建包含 DMG 和 ZIP 的 GitHub Release：

```bash
git tag v0.1.0
git push origin v0.1.0
```

工作流复用 Paytick 的签名/公证 secret 契约。首次发版前，在本仓库 **Settings → Secrets and variables → Actions** 配置：

- `BUILD_CERTIFICATE_BASE64`：Developer ID Application 证书导出的 `.p12` 再经 Base64 编码的内容。
- `P12_PASSWORD`、`KEYCHAIN_PASSWORD`。
- `CODE_SIGN_IDENTITY`：例如 `Developer ID Application: Your Name (TEAMID)`。
- `APPLE_ID`、`APPLE_APP_PASSWORD`、`APPLE_TEAM_ID`：用于 Apple notarization。

没有这些 secrets 时工作流会在签名步骤失败，且不会发布未签名包；这比把无法直接打开的包标记为正式 Release 更可靠。

纯单元测试使用注入的 HTTP 响应，不连接真实 controller，也不会修改游戏或网络：

```bash
xcodebuild \
  -project HearthstoneTool/HSQuickReconnect.xcodeproj \
  -scheme HSQuickReconnect \
  -destination 'platform=macOS' \
  -derivedDataPath /tmp/HSQuickReconnect-derived \
  CODE_SIGNING_ALLOWED=NO \
  -only-testing:HSQuickReconnectTests test
```

2026-07-22 在当前 Mac 上完成了两轮受控机制验证：生产 Swift 客户端成功读取 ClashX Pro `7f529a` 的真实连接表；第二轮同时生成符合本次启动时间约束的合成 `GameNetLogger.log` 和 Hearthstone 路径 TCP 流，生产解析器连续两次取得相同证据并精确选中唯一连接，只发送一次 DELETE，目标 ID 消失且进程实际收到 EOF。后续本机真实炉石测试已确认该路径可触发客户端重连并跳过目标战斗动画；诊断只输出 IP 地址族与端口。

## 已知边界

- 应用不负责启动、配置或清理 TUN；这些属于用户选择的 controller 客户端。
- 应用只读取本场游戏服端点，不读取或推断对局阶段；用户必须自行确认按键时机。
- `GameNetLogger.log` 缺失、未启用、权限不足或无法证明为本次启动生成时，按钮会安全不执行。
- controller 接受请求且 ID 消失仍不能排除目标恰好自然结束；真实炉石是否进入期望重连分支必须看游戏表现。
- 不支持 UNIX domain socket controller；第一版只支持严格 loopback HTTP。
- Hearthstone 更新可能改变进程或连接特征，届时应用会安全拒绝。
- 旧工具遗留的 root 所有 PF 文件不由本应用加载、修改或删除。

## 条款与账号风险

主动断开连接以提前结束动画可能被 Blizzard 解释为影响或便利游戏玩法的未授权方法。请勿把本工具描述为“无封号风险”或“官方允许”。不要在天梯、赛事或有不知情玩家参与的公开对局中进行重复测试。

## 反馈与贡献

这是独立项目，与 Blizzard Entertainment 没有隶属或授权关系。提交问题前请先阅读 [贡献指南](CONTRIBUTING.md)；不要粘贴 Controller `secret`、完整游戏日志或原始连接 ID。安全问题请遵循 [安全策略](SECURITY.md)，不要公开披露。

研究依据和验证计划见：

- [`specs/003-reliable-one-click-reconnect/research.md`](specs/003-reliable-one-click-reconnect/research.md)
- [`specs/003-reliable-one-click-reconnect/plan.md`](specs/003-reliable-one-click-reconnect/plan.md)
