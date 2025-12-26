#!/bin/bash

# 网络阻断和恢复脚本
# 用户: miniLV
# 版本: 2.0 - 支持端口精确阻断和可选 UDP 模式

export PATH="/usr/bin:/bin:/usr/sbin:/sbin"

# 参数解析
# $1: 断网时长（秒），默认20秒
# $2: 阻断模式，"tcp"（默认）或 "all"（TCP+UDP）
DURATION=${1:-20}
MODE=${2:-tcp}

# 根据模式生成阻断规则
if [ "$MODE" = "all" ]; then
    PROTOCOL="{tcp, udp}"
    MODE_DESC="TCP+UDP"
else
    PROTOCOL="tcp"
    MODE_DESC="TCP"
fi

echo "[A] 正在阻断游戏端口 (${MODE_DESC} 1119/3724)..."

# 先测试sudo密码
if ! echo "${SUDO_PASSWORD}" | /usr/bin/sudo -S /usr/bin/whoami > /dev/null 2>&1; then
    echo "[ERROR] 管理员密码验证失败，请重新设置密码"
    exit 1
fi

# 启用pfctl (开发模式下可能失败，但继续执行)
if ! echo "${SUDO_PASSWORD}" | /usr/bin/sudo -S /sbin/pfctl -e > /dev/null 2>&1; then
    echo "Warning: pfctl启用失败 (开发模式下正常，发布版本需要完整磁盘访问权限)"
    # 在开发模式下不退出，继续执行
fi

# 创建阻断规则
RULE="block drop out quick proto ${PROTOCOL} from any to any port {1119, 3724}"
if ! echo "${SUDO_PASSWORD}" | /usr/bin/sudo -S /bin/bash -c "/bin/echo '${RULE}' > /etc/pf.blockall.conf" 2>/dev/null; then
    echo "[ERROR] 创建网络阻断规则失败"
    exit 1
fi

# 加载阻断规则
if ! echo "${SUDO_PASSWORD}" | /usr/bin/sudo -S /sbin/pfctl -f /etc/pf.blockall.conf > /dev/null 2>&1; then
    echo "[ERROR] 加载网络阻断规则失败"
    exit 1
fi

echo "[B] 游戏端口已阻断 (${MODE_DESC})，${DURATION} 秒后恢复..."

# 等待指定时间
/bin/sleep "${DURATION}"

# 恢复网络 - 加载原始配置
echo "${SUDO_PASSWORD}" | /usr/bin/sudo -S /sbin/pfctl -f /etc/pf.conf > /dev/null 2>&1

echo "[C] 网络已恢复"
