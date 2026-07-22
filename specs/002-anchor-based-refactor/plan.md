# Implementation Plan: Anchor 锚点机制与 Sequoia 兼容性重构

> [!CAUTION]
> **历史废弃文档。** PF、固定端口和管理员密码方案已于 2026-07-22 从应用移除。不得执行本文命令；当前实现与安全边界以 `specs/003-reliable-one-click-reconnect/` 为准。

**Branch**: `002-anchor-based-refactor` | **Date**: 2026-01-23 | **Spec**: [spec.md](./spec.md)

## Summary

将当前的"直接覆盖配置文件"方式重构为"Anchor 锚点注入"方式，增强 macOS Sequoia/Sonoma 兼容性，添加系统通知支持，并将端口配置化。

## Technical Context

**Language/Version**: Swift 5.0 + Bash Script  
**Primary Dependencies**: SwiftUI, Foundation, Security (Keychain), Carbon (Hotkey)  
**Target Platform**: macOS 11.0+ (特别优化 Sequoia 15.x)  
**Project Type**: Single macOS Desktop Application

## Current Implementation Analysis

### 当前脚本逻辑 (`network_block_script.sh`)

```bash
# 当前：直接覆盖配置文件
RULE="block drop out quick proto ${PROTOCOL} from any to any port {1119, 3724}"
echo '${RULE}' > /etc/pf.blockall.conf
pfctl -f /etc/pf.blockall.conf

# 恢复：加载原始配置
pfctl -f /etc/pf.conf
```

**问题**：
1. 直接覆盖可能丢失用户自定义规则
2. 未显式刷新 pf 状态，Sequoia 上可能失效
3. 创建了临时文件 `/etc/pf.blockall.conf`

### 目标架构

```bash
# 新方案：使用 Anchor 机制
ANCHOR="org.hearthstonetool.disconnect"

# 断网：注入到独立 Anchor
echo "$RULE" | pfctl -a "$ANCHOR" -f -

# 恢复：清空 Anchor
pfctl -a "$ANCHOR" -F all
```

## Implementation Phases

### Phase 1: 重构脚本 - Anchor 机制

**目标**: 使用 Anchor 替代直接覆盖配置文件

**修改文件**: `network_block_script.sh`

**核心变更**:

```diff
- # 创建阻断规则文件
- RULE="block drop out quick proto ${PROTOCOL} from any to any port {1119, 3724}"
- echo '${RULE}' > /etc/pf.blockall.conf
- pfctl -f /etc/pf.blockall.conf

+ # 使用 Anchor 机制注入规则
+ ANCHOR="org.hearthstonetool.disconnect"
+ RULE="block drop out quick proto ${PROTOCOL} from any to any port {1119, 3724}"
+ echo "$RULE" | pfctl -a "$ANCHOR" -f -
```

**恢复逻辑变更**:

```diff
- # 恢复：加载原始配置
- pfctl -f /etc/pf.conf

+ # 恢复：清空 Anchor（保持系统其他规则不变）
+ pfctl -a "$ANCHOR" -F all
```

### Phase 2: Sequoia/Sonoma 兼容性增强

**目标**: 确保在最新 macOS 版本上稳定工作

**新增逻辑**:

```bash
# 1. 强制刷新 pf 状态（解决 Sequoia 静默挂起问题）
sudo pfctl -f /etc/pf.conf 2>/dev/null

# 2. 显式启用 pf 并获取 Token
sudo pfctl -E 2>/dev/null
```

### Phase 3: 系统通知支持

**目标**: 添加 macOS 系统通知中心反馈

**实现方式**: 使用 osascript

```bash
# 断网通知
osascript -e 'display notification "游戏端口已阻断，等待重连..." with title "炉石拔线助手"'

# 恢复通知
osascript -e 'display notification "网络已恢复" with title "炉石拔线助手"'
```

### Phase 4: 端口配置化

**目标**: 将硬编码端口提取为配置常量

**脚本配置**:

```bash
# 端口配置（便于未来更新）
GAME_PORTS="1119, 3724"
```

**Swift 配置** (`NetworkManager.swift`):

```swift
struct NetworkConfig {
    static let gamePorts = [1119, 3724]
    static let anchorName = "org.hearthstonetool.disconnect"
}
```

### Phase 5: Swift 代码同步更新

**修改文件**: `NetworkManager.swift`

1. 更新 `cleanupStaleRulesOnStartup()` 使用 Anchor 清理逻辑
2. 添加 NetworkConfig 配置结构体
3. 更新状态信息显示

### Phase 6: 文档更新

**修改文件**: `README.md`, `README_EN.md`

1. 更新技术实现说明
2. 添加 Sequoia 兼容性说明
3. 更新使用注意事项

## Risk Mitigation

| 风险 | 缓解措施 |
|------|----------|
| Anchor 不存在导致注入失败 | pfctl -a 会自动创建 Anchor |
| pfctl -E 需要 sudo | 已有密码管理机制 |
| 旧版 macOS 兼容性 | Anchor 机制从 macOS 10.6 开始支持 |

## File Change Summary

| 文件 | 变更类型 | 变更内容 |
|------|----------|----------|
| `network_block_script.sh` | 重构 | Anchor 机制 + Sequoia 兼容 + 系统通知 |
| `NetworkManager.swift` | 修改 | 配置结构体 + 清理逻辑更新 |
| `README.md` | 更新 | 技术说明更新 |

## Estimated Effort

| Phase | 预估时间 | 说明 |
|-------|----------|------|
| Phase 1 | 20 分钟 | 脚本 Anchor 重构 |
| Phase 2 | 10 分钟 | Sequoia 兼容性 |
| Phase 3 | 10 分钟 | 系统通知 |
| Phase 4 | 10 分钟 | 端口配置化 |
| Phase 5 | 15 分钟 | Swift 代码同步 |
| Phase 6 | 10 分钟 | 文档更新 |
| **总计** | **~75 分钟** | |
