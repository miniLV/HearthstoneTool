# 任务列表: Anchor 锚点机制与 Sequoia 兼容性重构

> [!CAUTION]
> **历史废弃文档。** PF、固定端口和管理员密码方案已于 2026-07-22 从应用移除。不得执行本文命令；当前实现与安全边界以 `specs/003-reliable-one-click-reconnect/` 为准。

**输入**: 设计文档来自 `/specs/002-anchor-based-refactor/`  
**前置条件**: plan.md (必需), spec.md (必需)

## 格式说明: `[ID] [P?] [Story] 描述`

- **[P]**: 可并行执行（不同文件，无依赖）
- **[Story]**: 所属用户故事（如 US1, US2, US3）

---

## 阶段 1: 脚本重构 - Anchor 机制 (P1)

**目标**: 使用 Anchor 替代直接覆盖配置文件，实现非侵入式规则管理

**独立测试**: 执行断网前后，`pfctl -s rules` 显示的系统规则数量不变

### 实现任务

- [x] T001 [US1] 在 `network_block_script.sh` 中定义 ANCHOR 常量 ✅
- [x] T002 [US1] 重构断网逻辑：使用 `pfctl -a $ANCHOR -f -` 注入规则 ✅
- [x] T003 [US1] 重构恢复逻辑：使用 `pfctl -a $ANCHOR -F all` 清空规则 ✅
- [x] T004 [US1] 移除 `/etc/pf.blockall.conf` 文件创建逻辑 ✅

**检查点**: ✅ Anchor 机制完成，规则不再覆盖系统配置

---

## 阶段 2: Sequoia/Sonoma 兼容性增强 (P1)

**目标**: 确保在最新 macOS 版本上稳定工作

### 实现任务

- [x] T005 [US2] 在断网前添加 `pfctl -f /etc/pf.conf` 强制刷新 pf 状态 ✅
- [x] T006 [US2] 在断网前添加 `pfctl -E` 显式启用 pf 并获取 Token ✅
- [x] T007 [US2] 添加 pf 状态检查逻辑，验证规则是否成功加载 ✅

**检查点**: ✅ macOS Sequoia 15.x 兼容性增强完成

---

## 阶段 3: 系统通知支持 (P2)

**目标**: 添加 macOS 系统通知中心反馈

### 实现任务

- [x] T008 [US3] 在断网成功时发送系统通知 "游戏端口已阻断" ✅
- [x] T009 [US3] 在网络恢复时发送系统通知 "网络已恢复" ✅

**检查点**: ✅ 断网和恢复时系统通知正确显示

---

## 阶段 4: 端口配置化 (P2)

**目标**: 将硬编码端口提取为配置常量

### 实现任务

- [x] T010 [P] [US4] 在脚本中定义 GAME_PORTS 配置常量 ✅
- [x] T011 [P] [US4] 在 NetworkManager.swift 中创建 NetworkConfig 结构体 ✅
- [x] T012 [US4] 更新规则生成逻辑使用配置常量 ✅

**检查点**: ✅ 端口定义集中管理

---

## 阶段 5: Swift 代码同步 (依赖阶段 1)

**目标**: 更新 Swift 代码以适配新的脚本逻辑

### 实现任务

- [x] T013 [US1] 更新 `cleanupStaleRulesOnStartup()` 使用 Anchor 清理 ✅
- [x] T014 [US1] 更新 deinit 中的清理逻辑 ✅
- [x] T015 [US4] 更新状态信息显示，包含 Anchor 信息 ✅

**检查点**: ✅ Swift 代码与脚本逻辑一致

---

## 阶段 6: 文档更新

**目标**: 更新技术文档

### 实现任务

- [x] T016 [P] 更新 README.md 技术实现部分 ✅
- [x] T017 [P] 添加 Sequoia 兼容性说明 ✅

**检查点**: ✅ 文档与实现同步

---

## 依赖关系与执行顺序

### 阶段依赖

- **阶段 1**: 无依赖 - 可立即开始（核心重构）
- **阶段 2**: 可与阶段 1 并行或紧随其后
- **阶段 3**: 可与阶段 1-2 并行
- **阶段 4**: 可与阶段 1-3 并行
- **阶段 5**: 依赖阶段 1 完成
- **阶段 6**: 依赖阶段 1-5 完成

### 任务内依赖

- T002, T003, T004 依赖 T001（先定义常量）
- T006, T007 依赖 T005
- T012 依赖 T010, T011
- T013, T014, T015 依赖阶段 1 完成

### 并行机会

- T010, T011 可并行（脚本和 Swift 分别修改）
- T016, T017 可并行（不同文档）

---

## 预估工时

| 阶段 | 任务数 | 预估时间 | 说明 |
|------|--------|----------|------|
| 阶段 1 | 4 | 20 分钟 | Anchor 核心重构 |
| 阶段 2 | 3 | 10 分钟 | Sequoia 兼容性 |
| 阶段 3 | 2 | 10 分钟 | 系统通知 |
| 阶段 4 | 3 | 10 分钟 | 端口配置化 |
| 阶段 5 | 3 | 15 分钟 | Swift 同步 |
| 阶段 6 | 2 | 10 分钟 | 文档更新 |
| **总计** | **17** | **~75 分钟** | |

---

## 自动提交策略

根据用户要求，每 200 行代码变更自动 commit：

- 阶段 1 完成后 commit: "refactor(script): implement Anchor mechanism for pf rules"
- 阶段 2 完成后 commit: "feat(script): add Sequoia/Sonoma compatibility"
- 阶段 3 完成后 commit: "feat(script): add system notification support"
- 阶段 4+5 完成后 commit: "refactor: port configuration and Swift sync"
- 阶段 6 完成后 commit: "docs: update technical documentation"

---

## 备注

- 每个阶段完成后应进行检查点验证
- 脚本修改后建议在终端手动测试 Anchor 命令
- 系统通知需要在非沙盒模式下测试
