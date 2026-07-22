# Technical Research: 基于端口的精确网络阻断策略

> [!CAUTION]
> **历史废弃文档。** PF、固定端口和管理员密码方案已于 2026-07-22 从应用移除。不得执行本文命令；当前实现与安全边界以 `specs/003-reliable-one-click-reconnect/` 为准。

**Branch**: `001-port-specific-blocking` | **Date**: 2025-12-26

## 1. 问题分析

### 1.1 当前实现的技术债务

当前 `network_block_script.sh` 使用以下规则阻断网络：

```bash
block drop out quick proto tcp from any to any
```

**问题**：
- 阻断**所有** TCP 出站流量
- 战网客户端 (Battle.net) 断线
- Discord、Spotify 等应用中断
- 浏览器无法访问网页

### 1.2 目标状态

仅阻断炉石传说游戏数据端口，保持其他网络连接正常：

```bash
block drop out quick proto tcp from any to any port {1119, 3724}
```

## 2. 技术验证

### 2.1 暴雪游戏端口分析

根据研究报告和官方文档，暴雪游戏使用以下端口：

| 服务 | 协议 | 端口 | 用途 | 需要阻断 |
|------|------|------|------|----------|
| 炉石传说游戏数据 | TCP | 1119 | 核心游戏数据流 | ✅ 是 |
| 炉石传说辅助数据 | TCP | 3724 | 辅助游戏数据流 | ✅ 是 |
| 炉石传说辅助通讯 | UDP | 1119, 3724 | 部分辅助通讯 | ⚠️ 可选 |
| 战网登录/聊天 | TCP | 443 | HTTPS 通讯 | ❌ 否 |
| 语音聊天 | UDP | 3478-3479 | 语音功能 | ❌ 否 |

### 2.2 macOS PF 防火墙验证

**pfctl 命令可用性验证**：

```bash
# 检查 pfctl 是否可用
which pfctl  # 输出: /sbin/pfctl

# 检查默认配置
cat /etc/pf.conf
```

**端口阻断规则语法验证**：

```bash
# 单端口阻断
block drop out quick proto tcp from any to any port 1119

# 多端口阻断（使用花括号）
block drop out quick proto tcp from any to any port {1119, 3724}

# TCP + UDP 阻断
block drop out quick proto {tcp, udp} from any to any port {1119, 3724}
```

### 2.3 规则加载方式对比

| 方式 | 命令 | 优点 | 缺点 |
|------|------|------|------|
| 文件加载 | `pfctl -f /path/to/rules.conf` | 可持久化，支持复杂规则 | 需要写入文件 |
| 标准输入 | `echo "rule" \| pfctl -f -` | 无需文件操作 | 不适合复杂规则 |
| 锚点方式 | `pfctl -a anchor -f rules` | 不影响主规则集 | 配置更复杂 |

**推荐**：继续使用文件加载方式，与当前实现保持一致。

## 3. 代码影响分析

### 3.1 需要修改的文件

| 文件 | 修改类型 | 修改内容 |
|------|----------|----------|
| `network_block_script.sh` | 核心修改 | 更改阻断规则为端口精确匹配 |
| `NetworkManager.swift` | 可选扩展 | 添加 UDP 阻断开关、阻断模式配置 |
| `ContentView.swift` | 可选扩展 | 设置界面添加阻断模式选项 |

### 3.2 最小可行修改

仅修改 `network_block_script.sh` 中的一行代码：

```diff
- echo "block drop out quick proto tcp from any to any"
+ echo "block drop out quick proto tcp from any to any port {1119, 3724}"
```

### 3.3 完整功能修改

1. **脚本支持参数化**：接收协议类型和端口列表作为参数
2. **Swift 配置**：添加 `BlockingMode` 枚举和 `BlockingConfiguration` 结构体
3. **UI 设置**：添加高级设置面板

## 4. 风险评估

### 4.1 低风险项

| 风险 | 可能性 | 影响 | 缓解措施 |
|------|--------|------|----------|
| pfctl 语法错误 | 低 | 阻断失败 | 脚本增加语法验证 |
| 恢复失败 | 低 | 网络异常 | 应用退出时强制恢复 |

### 4.2 中风险项

| 风险 | 可能性 | 影响 | 缓解措施 |
|------|--------|------|----------|
| 端口变更 | 中 | 功能失效 | 配置化端口，便于更新 |
| macOS 版本差异 | 中 | 部分用户无法使用 | 文档说明支持版本 |

## 5. 测试验证方案

### 5.1 手动测试步骤

```bash
# 1. 启用 pf
sudo pfctl -e

# 2. 创建测试规则文件
echo "block drop out quick proto tcp from any to any port {1119, 3724}" | sudo tee /tmp/pf-test.conf

# 3. 加载规则
sudo pfctl -f /tmp/pf-test.conf

# 4. 验证规则已加载
sudo pfctl -s rules

# 5. 测试：炉石传说应断开，浏览器应正常

# 6. 恢复默认规则
sudo pfctl -f /etc/pf.conf
```

### 5.2 自动化测试思路

- 使用 `nc` (netcat) 测试特定端口连通性
- 使用 `curl` 验证普通 HTTPS 流量正常
- 检测 pfctl 规则加载状态

## 6. 结论

✅ **技术方案完全可行**

- macOS pfctl 完整支持基于端口的精确阻断
- 仅需修改阻断规则字符串即可实现核心功能
- 可选的 UDP 阻断和配置化端口作为增强功能
