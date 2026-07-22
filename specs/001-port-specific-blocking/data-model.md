# Data Model: 基于端口的精确网络阻断策略

> [!CAUTION]
> **历史废弃文档。** PF、固定端口和管理员密码方案已于 2026-07-22 从应用移除。不得执行本文命令；当前实现与安全边界以 `specs/003-reliable-one-click-reconnect/` 为准。

**Branch**: `001-port-specific-blocking` | **Date**: 2025-12-26

## Overview

本功能主要涉及配置数据和运行时状态，不涉及持久化数据模型变更。以下为新增的配置模型设计。

## Configuration Models

### BlockingMode

阻断模式枚举，控制阻断的协议类型。

```swift
/// Network blocking mode configuration
enum BlockingMode: String, CaseIterable {
    /// Block only TCP connections (default, recommended)
    case tcpOnly = "tcp"
    
    /// Block both TCP and UDP connections
    case tcpAndUdp = "all"
    
    var displayName: String {
        switch self {
        case .tcpOnly: return "仅 TCP (推荐)"
        case .tcpAndUdp: return "TCP + UDP"
        }
    }
    
    var pfctlProtocol: String {
        switch self {
        case .tcpOnly: return "tcp"
        case .tcpAndUdp: return "{tcp, udp}"
        }
    }
}
```

### BlockingConfiguration

阻断配置结构体，集中管理所有阻断相关设置。

```swift
/// Configuration for network blocking behavior
struct BlockingConfiguration {
    /// Ports to block (default: Hearthstone game ports)
    var ports: [Int] = [1119, 3724]
    
    /// Blocking mode (TCP only or TCP+UDP)
    var mode: BlockingMode = .tcpOnly
    
    /// Duration in seconds
    var duration: Int = 20
    
    /// Generate PF rule string
    var pfRule: String {
        let portList = ports.map(String.init).joined(separator: ", ")
        return "block drop out quick proto \(mode.pfctlProtocol) from any to any port {\(portList)}"
    }
}
```

### BlockingSession (Runtime)

运行时会话状态，跟踪当前阻断操作的进度。

```swift
/// Runtime state for an active blocking session
struct BlockingSession {
    let id: UUID
    let startTime: Date
    let duration: Int
    let configuration: BlockingConfiguration
    
    var endTime: Date {
        startTime.addingTimeInterval(TimeInterval(duration))
    }
    
    var remainingSeconds: Int {
        max(0, Int(endTime.timeIntervalSinceNow))
    }
    
    var progress: Double {
        let elapsed = Date().timeIntervalSince(startTime)
        return min(1.0, elapsed / TimeInterval(duration))
    }
    
    var isComplete: Bool {
        Date() >= endTime
    }
}
```

## Storage Strategy

### UserDefaults Keys

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| `blockingMode` | String | `"tcp"` | 阻断模式 |
| `blockingDuration` | Int | `20` | 默认阻断时长（秒） |
| `blockingPorts` | [Int] | `[1119, 3724]` | 阻断端口列表 |

### Keychain (Existing)

| Service | Account | Description |
|---------|---------|-------------|
| `{BundleID}` | `adminPassword` | 管理员密码 |

## PF Configuration Files

### Temporary Rule File

**Path**: `/etc/pf.blockall.conf`

**Content Format**:
```
block drop out quick proto tcp from any to any port {1119, 3724}
```

### Default System Config

**Path**: `/etc/pf.conf`

Used for restoration after blocking session ends.

## State Transitions

```
┌─────────────┐
│    Idle     │
└──────┬──────┘
       │ triggerDisconnect()
       ▼
┌─────────────┐
│  Blocking   │ ─── isDisconnecting = true
│   Active    │     disconnectProgress: 0.0 → 1.0
└──────┬──────┘
       │ duration elapsed
       ▼
┌─────────────┐
│  Restoring  │ ─── pfctl -f /etc/pf.conf
└──────┬──────┘
       │ restore complete
       ▼
┌─────────────┐
│    Idle     │ ─── isDisconnecting = false
└─────────────┘
```

## Backward Compatibility

- 现有 `network_block_script.sh` 参数接口保持兼容
- 新增的第二参数 `MODE` 为可选，默认为 `tcp`
- 无需数据迁移
