# 炉石一键重连（macOS）

一个只接受手动触发的 macOS 原生重连工具。你在炉石战斗中点击“请求重连”后，工具只有在能唯一验证当前炉石游戏服连接时才会断开该连接，让客户端自行重连。

它不依赖其他代理应用或本地 HTTP API。

> “重连”不等于保证跳过动画。动画是否缩短取决于客户端和服务端状态；本工具不会对此作保证。

## 现在的实现状态

当前分支已实现原生方案的安全基础和全新界面：

- 原生 `NETransparentProxyProvider` 扩展 target；默认不接管任何流量。
- 严格的端点标准化与流选择策略：必须同时匹配当前会话端点、炉石签名身份，并且只存在一条可转发连接。
- App 与扩展的版本化、带过期时间的原子本地消息邮箱。
- 手动“请求重连”界面、状态说明、可关闭的浮动面板设置。

真正执行断开前仍有一个故意保留的 **Phase 0 硬门槛**：必须在真实炉石会话中验证“日志会话证据 ↔ 扩展所见流 ↔ 远端端点 ↔ 签名身份”是一对一关系，并证明扩展的流量范围不会影响其他应用。这个验证尚未通过时，程序会安全拒绝，不会回退到端口号、进程名、最新地址、第一条或最新一条连接的猜测。

## 为什么不是安装后立刻可用

macOS 网络扩展需要 Apple Developer Program 的有效 App ID / provisioning profile、签名、打包和一次系统批准。当前团队账号没有创建该 extension profile 的权限，因此 Xcode 无法为 `HearthstoneNativeFlowExtension` 自动生成 profile；这是 Apple 开发者后台权限问题，不是可用代码绕过的限制。

完成以下事项后，才能进行 Phase 0 的真实设备验证并把扩展嵌入主 app：

1. 由 Team Admin 为 `com.HearthstoneTool.HearthstoneTool.NativeFlowExtension` 创建/授权 macOS Network Extension 的开发 profile，包含 `app-proxy-provider` entitlement。
2. 在 Xcode 中签名并把 `HearthstoneNativeFlowExtension.appex` 嵌入 `HearthstoneTool.app` 的 `Contents/PlugIns`。
3. 首次运行时在系统提示中批准网络扩展。
4. 在真实炉石对局中完成关联和流量范围测试；未通过任一项就保持安全拒绝。

详细验收记录见 [implementation plan](specs/003-reliable-one-click-reconnect/implementation-plan.md)。

## 使用方式（验证完成后）

1. 打开工具；浮动面板默认显示在其他窗口上方。需要截图或录屏时，在“设置与诊断”中关闭“浮动显示”。
2. 启动炉石并在你确认需要重连时，手动点击“请求重连”。
3. 查看状态：
   - **已就绪**：扩展已批准，等待完整的当前会话流证据。
   - **已请求重连**：仅在唯一验证通过后显示。
   - **安全拒绝**：证据不足、候选不唯一或流不可安全操作；没有断开任何网络。

不会自动检测战斗、自动重连，也不包含胜率预测、截图、历史记录或录像功能。

## 开发与测试

```bash
xcodebuild \
  -project HearthstoneTool/HearthstoneTool.xcodeproj \
  -scheme HearthstoneTool \
  -configuration Debug \
  -destination 'platform=macOS' test
```

纯逻辑测试覆盖端点规范化、严格流选择和本地消息邮箱。构建主 app 不需要运行扩展 target；扩展 target 的签名/打包必须由拥有 Apple 团队权限的账号完成。

## 安全与隐私

- 不使用本机密钥或本地控制接口。
- 不上传流量内容、胜率、截图或游戏历史。
- 如果无法唯一确认目标，宁可不执行。
