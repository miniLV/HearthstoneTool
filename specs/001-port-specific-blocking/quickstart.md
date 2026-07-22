# Quick Start: 基于端口的精确网络阻断策略

> [!CAUTION]
> **历史废弃文档。** PF、固定端口和管理员密码方案已于 2026-07-22 从应用移除。不得执行本文命令；当前实现与安全边界以 `specs/003-reliable-one-click-reconnect/` 为准。

**Branch**: `001-port-specific-blocking` | **Date**: 2025-12-26

## 快速验证步骤

### 1. 验证当前阻断行为（修改前）

```bash
# 1. 启动炉石传说和战网客户端
# 2. 使用当前工具触发断网
# 3. 观察：炉石传说断开 ✓
# 4. 观察：战网客户端也断开 ✗ (这是要解决的问题)
# 5. 观察：浏览器无法访问网页 ✗
```

### 2. 手动测试新规则

在终端执行以下命令验证新规则的效果：

```bash
# 创建精确端口阻断规则
echo "block drop out quick proto tcp from any to any port {1119, 3724}" | sudo tee /tmp/pf-port-block.conf

# 启用 pf
sudo pfctl -e

# 加载规则
sudo pfctl -f /tmp/pf-port-block.conf

# 验证规则已加载
sudo pfctl -s rules
# 应显示: block drop out quick proto tcp from any to any port = 1119
#         block drop out quick proto tcp from any to any port = 3724

# === 现在进行验证 ===
# 1. 炉石传说应显示"连接中断"
# 2. 战网客户端应保持在线 ✓
# 3. 浏览器应能正常访问网页 ✓

# 恢复默认规则
sudo pfctl -f /etc/pf.conf
```

### 3. 应用代码修改

修改 `HearthstoneTool/HearthstoneTool/HearthstoneTool/network_block_script.sh`：

```diff
# 第 26 行
- if ! echo "${SUDO_PASSWORD}" | /usr/bin/sudo -S /bin/bash -c '/bin/echo "block drop out quick proto tcp from any to any" > /etc/pf.blockall.conf' 2>/dev/null; then
+ if ! echo "${SUDO_PASSWORD}" | /usr/bin/sudo -S /bin/bash -c '/bin/echo "block drop out quick proto tcp from any to any port {1119, 3724}" > /etc/pf.blockall.conf' 2>/dev/null; then
```

### 4. 构建并测试

```bash
# 在 Xcode 中构建
# 1. 打开 HearthstoneTool.xcodeproj
# 2. Cmd + B 构建
# 3. Cmd + R 运行

# 测试流程
# 1. 设置管理员密码
# 2. 启动炉石传说
# 3. 点击"断开炉石"按钮
# 4. 验证：
#    - 炉石传说断开连接 ✓
#    - 战网客户端保持在线 ✓
#    - 浏览器正常工作 ✓
```

## 常见问题排查

### Q: 规则没有生效？

```bash
# 检查 pf 是否启用
sudo pfctl -s info | grep Status

# 检查当前规则
sudo pfctl -s rules

# 手动启用 pf
sudo pfctl -e
```

### Q: 端口阻断后炉石传说没有断开？

可能原因：
1. 炉石传说使用了其他端口
2. 规则语法错误

排查步骤：
```bash
# 抓包查看实际端口
sudo tcpdump -i any -n "host $(dig +short us.actual.battle.net)" 2>/dev/null | head -20

# 验证规则语法
echo "block drop out quick proto tcp from any to any port {1119, 3724}" | sudo pfctl -n -f -
# 如果语法正确，不会有输出
```

### Q: 恢复后网络仍然异常？

```bash
# 强制恢复默认配置
sudo pfctl -f /etc/pf.conf

# 如果仍有问题，禁用 pf
sudo pfctl -d

# 重新启用
sudo pfctl -e
sudo pfctl -f /etc/pf.conf
```

## 开发环境要求

- macOS 11.0 (Big Sur) 或更高版本
- Xcode 13+
- 管理员权限（用于 pfctl 操作）

## 成功标准检查清单

- [ ] 炉石传说在阻断期间显示"连接中断"
- [ ] 战网客户端在阻断期间保持在线
- [ ] 浏览器在阻断期间可正常访问网页
- [ ] Discord/Spotify 在阻断期间正常工作
- [ ] 阻断结束后炉石传说自动重连
- [ ] 进度条和倒计时正常显示
