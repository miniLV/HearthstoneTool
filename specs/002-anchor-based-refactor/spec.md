# Feature Specification: Anchor 锚点机制与 Sequoia 兼容性重构

> [!CAUTION]
> **历史废弃文档。** PF、固定端口和管理员密码方案已于 2026-07-22 从应用移除。不得执行本文命令；当前实现与安全边界以 `specs/003-reliable-one-click-reconnect/` 为准。

**Feature Branch**: `002-anchor-based-refactor`  
**Created**: 2026-01-23  
**Status**: Draft  
**Input**: macOS 平台《炉石传说》网络中断工具深度研究报告

## Background

当前实现虽然已经完成了端口精确阻断功能，但存在以下架构问题：

1. **直接覆盖配置文件**：使用 `/etc/pf.blockall.conf` 直接覆盖规则，可能影响系统其他 pf 规则
2. **Sequoia/Sonoma 兼容性**：新版 macOS 可能静默挂起 pf 服务，需要显式刷新
3. **缺乏系统级反馈**：仅在应用 UI 中显示状态，用户可能看不到

## User Scenarios & Testing *(mandatory)*

### User Story 1 - 非侵入式规则管理 (Priority: P1)

作为用户，我希望断网工具不会影响系统原有的防火墙规则（如屏幕共享、SSH 等），实现"手术刀式"的精确阻断。

**Why this priority**: 当前实现直接覆盖 pf 配置，可能导致用户其他防火墙规则丢失。

**Independent Test**: 在执行断网前后，通过 `pfctl -s rules` 检查系统原有规则是否保持不变。

**Acceptance Scenarios**:

1. **Given** 用户系统存在自定义 pf 规则, **When** 执行断网操作, **Then** 自定义规则保持不变，仅 Anchor 中的规则生效
2. **Given** 断网操作完成并恢复, **When** 检查 pf 规则, **Then** Anchor 为空，系统规则完整

---

### User Story 2 - macOS Sequoia/Sonoma 兼容性 (Priority: P1)

作为使用最新 macOS 版本的用户，我希望断网功能能够稳定工作，不受系统 pf 状态管理变化的影响。

**Why this priority**: 研究报告指出新版 macOS 可能静默挂起 pf 服务。

**Independent Test**: 在 macOS Sequoia 15.x 上执行断网，验证规则立即生效。

**Acceptance Scenarios**:

1. **Given** macOS Sequoia 系统中 pf 处于休眠状态, **When** 执行断网, **Then** 脚本显式唤醒 pf 并成功加载规则
2. **Given** 断网执行中, **When** 检查 pf 状态, **Then** pf 处于 Enabled 状态且规则已加载

---

### User Story 3 - 系统通知反馈 (Priority: P2)

作为用户，我希望在断网和恢复时收到系统级通知，即使应用窗口最小化也能了解状态。

**Why this priority**: 增强用户体验，特别是使用快捷键触发时的反馈。

**Acceptance Scenarios**:

1. **Given** 用户触发断网, **When** 断网开始, **Then** 系统通知中心显示"游戏端口已阻断"
2. **Given** 断网时间到, **When** 网络恢复, **Then** 系统通知中心显示"网络已恢复"

---

### User Story 4 - 端口配置化 (Priority: P2)

作为开发者/高级用户，我希望端口配置是可扩展的，以便暴雪未来更改端口时能快速适配。

**Acceptance Scenarios**:

1. **Given** 端口定义在配置常量中, **When** 需要修改端口, **Then** 仅需修改配置文件，无需改动核心逻辑

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: 系统 MUST 使用 pf Anchor 机制注入/清空规则，不修改主配置文件
- **FR-002**: 系统 MUST 在执行阻断前调用 `pfctl -E` 显式唤醒 pf 服务
- **FR-003**: 系统 MUST 在规则加载前刷新 pf 状态 (`pfctl -f /etc/pf.conf`)
- **FR-004**: 系统 SHOULD 通过 osascript 发送系统通知
- **FR-005**: 系统 SHOULD 将端口号定义为配置常量

### Non-Functional Requirements

- **NFR-001**: 兼容 macOS 11.0 - macOS 15.x (Sequoia)
- **NFR-002**: 断网响应时间 < 2 秒
- **NFR-003**: 规则注入/清空操作不影响系统其他 pf 规则

## Technical Solution Summary

### Anchor 机制核心逻辑

```bash
# 定义锚点名称（避免与系统冲突）
ANCHOR="org.hearthstonetool.disconnect"

# 断网：向 Anchor 注入规则
echo "block drop out quick proto tcp from any to any port {1119, 3724}" | \
    sudo pfctl -a "$ANCHOR" -f -

# 恢复：清空 Anchor 规则
sudo pfctl -a "$ANCHOR" -F all
```

### Sequoia 兼容性增强

```bash
# 强制刷新 pf 状态
sudo pfctl -f /etc/pf.conf

# 显式启用 pf 并获取 Token
sudo pfctl -E
```

## Success Criteria *(mandatory)*

- **SC-001**: 执行断网前后，`pfctl -s rules` 显示的系统规则数量不变
- **SC-002**: 在 macOS Sequoia 15.x 上测试通过
- **SC-003**: 断网和恢复时系统通知正确显示

## Assumptions

1. 用户已授予应用管理员权限
2. macOS 系统 pf 服务可正常工作
3. 用户网络环境稳定
