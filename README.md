# HearthstoneTool

macOS 炉石传说酒馆战棋“一键跳过战斗动画”工具。

它不再使用 PF、固定端口或定时断开网络。应用先从**本次炉石进程启动后创建的** `GameNetLogger.log` 读取当前游戏服端点，再用这个 IP 与端口连续核对两次 Clash-compatible controller 快照；只有两份日志证据和两次连接身份都稳定且唯一匹配时，才关闭该连接一次，让客户端自行重连。

> 目前状态：当前 Mac 已用生产客户端读通真实 ClashX Pro controller，并用“本次启动日志证据 + 合成 Hearthstone 路径 TCP 流”跑通精确选择、单次 ID 关闭和 EOF；真实炉石跳动画仍未实测，不能视为官方支持或账号安全保证。

[English](README_EN.md)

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

## 一次性设置

在你信任的 Clash-compatible 客户端中启用以下能力。实际配置位置由客户端决定：

```yaml
external-controller: 127.0.0.1:9090 # 示例；请保留你客户端实际使用的端口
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

然后在 HearthstoneTool 设置页：

1. 填写配置中 `external-controller` 的实际地址和同一个 secret（例如客户端监听 `127.0.0.1:53378`，就填 `127.0.0.1:53378`；`http://` 可省略）。
2. 点击“测试控制器”。
3. 炉石进入酒馆战棋对局后点击“检查游戏服连接”，先确认工具找到本次启动生成的游戏服证据和唯一连接。
4. 只有诊断显示唯一游戏服候选时，主按钮或全局快捷键才会执行单连接关闭。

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
  -project HearthstoneTool/HearthstoneTool.xcodeproj \
  -scheme HearthstoneTool \
  -configuration Debug \
  -destination 'platform=macOS' \
  -derivedDataPath /tmp/HearthstoneTool-derived \
  CODE_SIGNING_ALLOWED=NO build
```

纯单元测试使用注入的 HTTP 响应，不连接真实 controller，也不会修改游戏或网络：

```bash
xcodebuild \
  -project HearthstoneTool/HearthstoneTool.xcodeproj \
  -scheme HearthstoneTool \
  -destination 'platform=macOS' \
  -derivedDataPath /tmp/HearthstoneTool-derived \
  CODE_SIGNING_ALLOWED=NO \
  -only-testing:HearthstoneToolTests test
```

2026-07-22 在当前 Mac 上完成了两轮受控机制验证：生产 Swift 客户端成功读取 ClashX Pro `7f529a` 的真实连接表；第二轮同时生成符合本次启动时间约束的合成 `GameNetLogger.log` 和 Hearthstone 路径 TCP 流，生产解析器连续两次取得相同证据并精确选中唯一连接，只发送一次 DELETE，目标 ID 消失且进程实际收到 EOF。诊断只输出 IP 地址族与端口。临时进程、日志、源码和二进制随后全部删除。该结果证明日志支持的单连接关闭机制，不证明真实炉石一定跳过动画。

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

研究依据和验证计划见：

- [`specs/003-reliable-one-click-reconnect/research.md`](specs/003-reliable-one-click-reconnect/research.md)
- [`specs/003-reliable-one-click-reconnect/plan.md`](specs/003-reliable-one-click-reconnect/plan.md)
