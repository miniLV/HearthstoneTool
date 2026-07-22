# Script Interface Contract: network_block_script.sh

> [!CAUTION]
> **历史废弃文档。** PF、固定端口和管理员密码方案已于 2026-07-22 从应用移除。不得执行本文命令；当前实现与安全边界以 `specs/003-reliable-one-click-reconnect/` 为准。

**Version**: 2.0.0  
**Date**: 2025-12-26

## Overview

定义 `network_block_script.sh` 的输入输出接口规范，确保 Swift 应用与 Shell 脚本之间的通信协议一致。

## Interface Signature

```bash
./network_block_script.sh [DURATION] [MODE]
```

### Parameters

| Parameter | Position | Type | Required | Default | Description |
|-----------|----------|------|----------|---------|-------------|
| `DURATION` | $1 | Integer | No | 20 | 阻断持续时间（秒） |
| `MODE` | $2 | String | No | "tcp" | 阻断模式："tcp" 或 "all" |

### Environment Variables

| Variable | Required | Description |
|----------|----------|-------------|
| `SUDO_PASSWORD` | Yes | 管理员密码，用于执行 sudo 命令 |

## Output Protocol

### Standard Output (stdout)

脚本通过 stdout 输出状态消息，Swift 应用解析这些消息更新 UI。

| Message Pattern | Meaning | UI Action |
|-----------------|---------|-----------|
| `[A] 正在阻断...` | 阻断开始 | 显示"正在阻断游戏端口..." |
| `[B] 网络已阻断...` | 阻断生效 | 启动进度条计时器 |
| `[C] 网络已恢复` | 恢复完成 | 显示"网络已恢复" |
| `[ERROR] *` | 错误发生 | 显示错误信息，停止进度 |

### Exit Codes

| Code | Meaning |
|------|---------|
| 0 | 成功完成 |
| 1 | 执行失败（密码错误、规则加载失败等） |

## Usage Examples

### Basic Usage (TCP Only)

```bash
# Swift 调用
task.arguments = [scriptPath, "20"]
task.environment = ["SUDO_PASSWORD": password]
```

### Advanced Usage (TCP + UDP)

```bash
# Swift 调用
task.arguments = [scriptPath, "20", "all"]
task.environment = ["SUDO_PASSWORD": password]
```

## PF Rule Generation

### Mode: tcp (default)

```
block drop out quick proto tcp from any to any port {1119, 3724}
```

### Mode: all

```
block drop out quick proto {tcp, udp} from any to any port {1119, 3724}
```

## Error Handling

### Password Validation Failure

```
stdout: [ERROR] 管理员密码验证失败，请重新设置密码
exit_code: 1
```

### Rule Creation Failure

```
stdout: [ERROR] 创建网络阻断规则失败
exit_code: 1
```

### Rule Loading Failure

```
stdout: [ERROR] 加载网络阻断规则失败
exit_code: 1
```

## Backward Compatibility

- v1.x 脚本仅接受 `DURATION` 参数
- v2.0 添加可选 `MODE` 参数，默认值保持 v1.x 行为
- 现有 Swift 代码无需修改即可使用 v2.0 脚本
