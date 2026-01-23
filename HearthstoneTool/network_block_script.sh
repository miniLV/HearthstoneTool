#!/bin/bash

# =============================================================================
# 炉石拔线助手 - 网络阻断脚本
# 
# 版本: 3.0 - Anchor 锚点机制 + Sequoia 兼容性
# 作者: HearthstoneTool Team
# 
# 技术原理:
#   使用 macOS 原生 Packet Filter (pf) 子系统，通过 Anchor 机制实现
#   非侵入式的端口精确阻断，不影响系统其他防火墙规则。
#
# 参考文档:
#   - macOS pf.conf(5) man page
#   - OpenBSD PF User's Guide
#   - Deep Research: macOS 网络中断工具技术实现方案
# =============================================================================

export PATH="/usr/bin:/bin:/usr/sbin:/sbin"

# -----------------------------------------------------------------------------
# 配置常量
# -----------------------------------------------------------------------------

# Anchor 名称（使用反向域名格式避免与系统冲突）
ANCHOR="org.hearthstonetool.disconnect"

# 游戏端口配置（暴雪官方端口）
# - TCP 1119: 炉石传说核心游戏数据流
# - TCP 3724: 炉石传说辅助数据流
GAME_PORTS="1119, 3724"

# -----------------------------------------------------------------------------
# 参数解析
# -----------------------------------------------------------------------------

# $1: 断网时长（秒），默认20秒
# $2: 阻断模式，"tcp"（默认）或 "all"（TCP+UDP）
DURATION=${1:-20}
MODE=${2:-tcp}

# 根据模式生成协议配置
if [ "$MODE" = "all" ]; then
    PROTOCOL="{tcp, udp}"
    MODE_DESC="TCP+UDP"
else
    PROTOCOL="tcp"
    MODE_DESC="TCP"
fi

# -----------------------------------------------------------------------------
# 辅助函数
# -----------------------------------------------------------------------------

# 发送系统通知
send_notification() {
    local title="炉石拔线助手"
    local message="$1"
    /usr/bin/osascript -e "display notification \"${message}\" with title \"${title}\"" 2>/dev/null
}

# 验证 sudo 密码
verify_password() {
    if ! echo "${SUDO_PASSWORD}" | /usr/bin/sudo -S /usr/bin/whoami > /dev/null 2>&1; then
        echo "[ERROR] 管理员密码验证失败，请重新设置密码"
        send_notification "密码验证失败，请重新设置"
        return 1
    fi
    return 0
}

# 刷新 pf 状态（Sequoia/Sonoma 兼容性）
refresh_pf_state() {
    # 强制刷新 pf 状态，解决 Sequoia 静默挂起问题
    echo "${SUDO_PASSWORD}" | /usr/bin/sudo -S /sbin/pfctl -f /etc/pf.conf 2>/dev/null
    
    # 显式启用 pf 并获取 Token（-E 比 -e 更可靠）
    echo "${SUDO_PASSWORD}" | /usr/bin/sudo -S /sbin/pfctl -E 2>/dev/null
}

# 注入阻断规则到 Anchor
inject_blocking_rule() {
    local rule="block drop out quick proto ${PROTOCOL} from any to any port {${GAME_PORTS}}"
    
    # 使用 Anchor 机制注入规则（非侵入式）
    # 注意：需要用 bash -c 来正确处理管道，将规则传给 pfctl -f -
    if ! echo "${SUDO_PASSWORD}" | /usr/bin/sudo -S /bin/bash -c "echo '${rule}' | /sbin/pfctl -a '${ANCHOR}' -f -" 2>/dev/null; then
        echo "[ERROR] 注入阻断规则失败"
        return 1
    fi
    return 0
}

# 清空 Anchor 规则（恢复网络）
flush_anchor_rules() {
    # 清空 Anchor 中的所有规则，保持系统其他规则不变
    echo "${SUDO_PASSWORD}" | /usr/bin/sudo -S /sbin/pfctl -a "${ANCHOR}" -F all 2>/dev/null
}

# 验证规则是否生效
verify_rules_loaded() {
    local rules
    rules=$(echo "${SUDO_PASSWORD}" | /usr/bin/sudo -S /sbin/pfctl -a "${ANCHOR}" -s rules 2>/dev/null)
    
    if echo "$rules" | /usr/bin/grep -q "block drop"; then
        return 0  # 规则已加载
    else
        return 1  # 规则未加载
    fi
}

# -----------------------------------------------------------------------------
# 主流程
# -----------------------------------------------------------------------------

echo "[A] 正在阻断游戏端口 (${MODE_DESC} ${GAME_PORTS})..."

# 步骤 1: 验证密码
if ! verify_password; then
    exit 1
fi

# 步骤 2: 刷新 pf 状态（Sequoia/Sonoma 兼容性关键步骤）
refresh_pf_state

# 步骤 3: 注入阻断规则到 Anchor
if ! inject_blocking_rule; then
    echo "[ERROR] 创建网络阻断规则失败"
    exit 1
fi

# 步骤 4: 验证规则是否生效
if ! verify_rules_loaded; then
    echo "[WARNING] 规则可能未正确加载，但将继续执行"
fi

echo "[B] 游戏端口已阻断 (${MODE_DESC})，${DURATION} 秒后恢复..."
send_notification "游戏端口已阻断，${DURATION}秒后恢复"

# 步骤 5: 等待指定时间
/bin/sleep "${DURATION}"

# 步骤 6: 清空 Anchor 规则恢复网络
flush_anchor_rules

echo "[C] 网络已恢复"
send_notification "网络已恢复，游戏正在重连"

exit 0
