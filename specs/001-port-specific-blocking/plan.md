# Implementation Plan: 基于端口的精确网络阻断策略

> [!CAUTION]
> **历史废弃文档。** PF、固定端口和管理员密码方案已于 2026-07-22 从应用移除。不得执行本文命令；当前实现与安全边界以 `specs/003-reliable-one-click-reconnect/` 为准。

**Branch**: `001-port-specific-blocking` | **Date**: 2025-12-26 | **Spec**: [spec.md](./spec.md)  
**Input**: Feature specification from `/specs/001-port-specific-blocking/spec.md`

## Summary

将当前的"全量 TCP 阻断"策略升级为"精确端口阻断"策略，仅阻断炉石传说游戏数据端口 (TCP 1119, 3724)，保持战网客户端和系统其他网络应用正常连接。技术实现基于 macOS 原生 pfctl 防火墙，修改阻断规则从 `block drop out quick proto tcp from any to any` 改为 `block drop out quick proto tcp from any to any port {1119, 3724}`。

## Technical Context

**Language/Version**: Swift 5.0 + Bash Script  
**Primary Dependencies**: SwiftUI, Foundation, Security (Keychain), Carbon (Hotkey)  
**Storage**: macOS Keychain (密码存储), UserDefaults (用户偏好)  
**Testing**: XCTest (已存在测试目录结构)  
**Target Platform**: macOS 11.0+  
**Project Type**: Single macOS Desktop Application  
**Performance Goals**: 阻断生效 <2秒，恢复生效 <1秒  
**Constraints**: 需要 root 权限执行 pfctl 命令  
**Scale/Scope**: 单用户桌面应用

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

由于项目尚未定义 Constitution 文件，以下为基于项目现状的自定义检查点：

| 检查项 | 状态 | 说明 |
|--------|------|------|
| 使用原生系统 API | ✅ Pass | pfctl 是 macOS 原生工具 |
| 最小权限原则 | ✅ Pass | 仅请求必要的 sudo 权限 |
| 安全存储敏感信息 | ✅ Pass | 密码存储在 Keychain |
| 优雅降级 | ✅ Pass | 错误时显示明确提示 |
| 自动恢复机制 | ✅ Pass | 脚本确保规则恢复 |

## Project Structure

### Documentation (this feature)

```text
specs/001-port-specific-blocking/
├── spec.md              # Feature specification
├── plan.md              # This file
├── research.md          # Phase 0 research output
├── data-model.md        # Data model design
├── quickstart.md        # Quick start guide
├── checklists/
│   └── requirements.md  # Spec quality checklist
└── tasks.md             # Phase 2 output (NOT created by /speckit.plan)
```

### Source Code (repository root)

```text
HearthstoneTool/
└── HearthstoneTool/
    └── HearthstoneTool/
        ├── HearthstoneToolApp.swift    # App entry point
        ├── ContentView.swift           # Main UI
        ├── NetworkManager.swift        # Network operations [MODIFY]
        ├── DebugConsoleView.swift      # Debug UI
        ├── network_block_script.sh     # PF blocking script [MODIFY - CORE]
        ├── HearthstoneTool.entitlements
        └── Assets.xcassets/

HearthstoneToolTests/                   # Unit tests
HearthstoneToolUITests/                 # UI tests
```

**Structure Decision**: 这是一个单体 macOS 应用项目，所有源代码位于 `HearthstoneTool/HearthstoneTool/HearthstoneTool/` 目录下。本次修改主要涉及 Shell 脚本和 Swift NetworkManager。

## Implementation Phases

### Phase 1: Core - 精确端口阻断 (P1 User Story)

**目标**: 实现仅阻断 TCP 1119/3724 端口的核心功能

**修改文件**: `network_block_script.sh`

**具体变更**:

```diff
# 文件: HearthstoneTool/HearthstoneTool/HearthstoneTool/network_block_script.sh

- echo "block drop out quick proto tcp from any to any"
+ echo "block drop out quick proto tcp from any to any port {1119, 3724}"
```

**验收标准**:
- 阻断期间炉石传说断开连接
- 阻断期间战网客户端保持在线
- 阻断期间浏览器可正常访问网页

### Phase 2: Enhancement - 可选 UDP 阻断 (P2 User Story)

**目标**: 提供 TCP+UDP 可选阻断模式

**修改文件**: 
- `network_block_script.sh` - 接收阻断模式参数
- `NetworkManager.swift` - 添加阻断模式配置
- `ContentView.swift` - 添加设置选项 (可选)

**脚本增强**:

```bash
# 接收参数: $1=时长, $2=模式(tcp/all)
DURATION=${1:-20}
MODE=${2:-tcp}

if [ "$MODE" = "all" ]; then
    RULE="block drop out quick proto {tcp, udp} from any to any port {1119, 3724}"
else
    RULE="block drop out quick proto tcp from any to any port {1119, 3724}"
fi

echo "$RULE" > /etc/pf.blockall.conf
```

### Phase 3: Robustness - 异常恢复保障 (Edge Cases)

**目标**: 确保应用异常退出时网络能自动恢复，启动时清理残留规则

**方案**:
1. 在 `NetworkManager.deinit` 中添加清理逻辑
2. 使用 trap 机制在脚本中处理信号
3. 在 `NetworkManager.init` 中添加启动时规则清理检查
4. 使用 DebugLogger 记录阻断事件供调试

### Phase 4: UI Enhancement - 状态信息优化 (P2 User Story)

**目标**: 更新 UI 状态信息以反映精确端口阻断

**修改文件**: `NetworkManager.swift`

**状态信息变更**:

```swift
// 当前
"正在阻断所有TCP连接..."

// 优化后
"正在阻断游戏端口 (1119/3724)..."
```

## Risk Mitigation

| 风险 | 缓解措施 |
|------|----------|
| 端口变更导致功能失效 | 将端口号配置化，便于未来更新 |
| pfctl 规则语法错误 | 增加规则验证步骤 |
| 恢复失败导致网络异常 | 应用启动时主动检查并恢复默认规则 |

## Complexity Tracking

> 本功能实现简单，无需复杂架构变更

| 变更 | 复杂度 | 理由 |
|------|--------|------|
| 脚本规则修改 | 低 | 仅修改一行规则字符串 |
| 可选 UDP 阻断 | 中 | 需要参数传递和配置管理 |
| 异常恢复机制 | 中 | 需要处理多种退出场景 |

## Dependencies

- **无外部依赖**: 所有功能基于 macOS 原生组件
- **内部依赖**: Phase 2/3/4 依赖 Phase 1 完成

## Estimated Effort

| Phase | 预估时间 | 说明 |
|-------|----------|------|
| Phase 1 | 15 分钟 | 单行代码修改 + 测试验证 |
| Phase 2 | 1 小时 | 脚本参数化 + Swift 配置 |
| Phase 3 | 30 分钟 | 清理逻辑和启动检查 |
| Phase 4 | 15 分钟 | 状态文本更新 |
| **总计** | **~2 小时** | |
