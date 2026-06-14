#!/usr/bin/env bash
# =============================================================================
# Linux 服务器初始化设置脚本
# 用途：全新或已有 Ubuntu/Debian 服务器的 SSH + Claude Code 配置
# 用法：curl -fsSL <raw-github-url> | sudo bash
#      或 wget -qO- <raw-github-url> | sudo bash
# =============================================================================

set -euo pipefail

# ---------- 配色 ----------
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

info()  { echo -e "${CYAN}[INFO]${NC}  $*"; }
ok()    { echo -e "${GREEN}[OK]${NC}    $*"; }
warn()  { echo -e "${YELLOW}[WARN]${NC}  $*"; }
fail()  { echo -e "${RED}[FAIL]${NC}  $*"; exit 1; }

# ---------- 检查 root ----------
if [[ $EUID -ne 0 ]]; then
    fail "请用 sudo 运行此脚本，或以 root 身份运行。"
fi

# ---------- 配置变量（可根据需要修改）----------
SSH_PORT=22
EXTRA_SSH_PORT=2222
PUBKEY="ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIPAVdeBmd+d8HTJ0B8b2ZOtVPM129i0BoIGqg4alCXSQ morganliu@me.com"
CLAUDE_CONFIG_DIR="/etc/claude-code"
CLAUDE_CONFIG_FILE="${CLAUDE_CONFIG_DIR}/managed-settings.json"

echo "============================================"
echo "   Linux 服务器初始化设置"
echo "============================================"
echo ""

# =========================================
# 1. 安装 & 配置 OpenSSH Server
# =========================================
info "Step 1/3: 配置 SSH 服务"

info "  更新软件包列表..."
apt-get update -qq

if ! dpkg -l | grep -qw openssh-server; then
    info "  安装 openssh-server..."
    apt-get install -y -qq openssh-server
    ok "openssh-server 安装完成"
else
    ok "openssh-server 已安装，跳过"
fi

info "  设置 ssh 服务开机自启..."
systemctl enable ssh 2>/dev/null || systemctl enable sshd 2>/dev/null || true
systemctl restart ssh 2>/dev/null || systemctl restart sshd 2>/dev/null || true

if systemctl is-active --quiet ssh 2>/dev/null || systemctl is-active --quiet sshd 2>/dev/null; then
    ok "SSH 服务正在运行"
else
    warn "SSH 服务状态异常，请手动检查"
fi

# =========================================
# 2. 配置防火墙
# =========================================
info "  配置 UFW 防火墙..."

# 检查 ufw 是否已安装
if ! command -v ufw &>/dev/null; then
    apt-get install -y -qq ufw
fi

# 允许 SSH 端口（幂等：重复添加不会报错）
ufw allow ${SSH_PORT}/tcp 2>/dev/null || true
ufw allow ${EXTRA_SSH_PORT}/tcp 2>/dev/null || true

# 如果 ufw 未启用则启用（--force 避免交互式确认）
if ufw status | grep -qw inactive; then
    info "  启用 UFW..."
    ufw --force enable
    ok "UFW 已启用"
else
    ok "UFW 已在运行中"
fi

ok "SSH 配置完成"

# =========================================
# 3. 写入 SSH 公钥
# =========================================
echo ""
info "Step 2/3: 写入 SSH 公钥"

# 找到目标用户：如果是通过 sudo 运行的，SUDO_USER 是原始用户
TARGET_USER="${SUDO_USER:-root}"
TARGET_HOME=$(eval echo "~${TARGET_USER}")

SSH_DIR="${TARGET_HOME}/.ssh"
AUTH_FILE="${SSH_DIR}/authorized_keys"

# 非 root 用户需要通过 sudo 获取其 home 目录
if [[ "${TARGET_USER}" == "root" ]]; then
    SSH_DIR="/root/.ssh"
    AUTH_FILE="/root/.ssh/authorized_keys"
fi

info "  目标用户: ${TARGET_USER}"
info "  SSH 目录: ${SSH_DIR}"

# 创建 .ssh 目录（如果不存在）
mkdir -p "${SSH_DIR}"
chmod 700 "${SSH_DIR}"

# 写入公钥（如果已存在则跳过）
if [[ -f "${AUTH_FILE}" ]] && grep -qF "${PUBKEY}" "${AUTH_FILE}" 2>/dev/null; then
    ok "公钥已存在于 authorized_keys，跳过"
else
    echo "${PUBKEY}" >> "${AUTH_FILE}"
    chmod 600 "${AUTH_FILE}"
    ok "公钥已写入 authorized_keys"
fi

# 修正权限归属（非 root 用户）
if [[ "${TARGET_USER}" != "root" ]]; then
    chown -R "${TARGET_USER}:${TARGET_USER}" "${SSH_DIR}"
fi

# =========================================
# 4. 写入 Claude Code 配置
# =========================================
echo ""
info "Step 3/3: 写入 Claude Code 配置"

mkdir -p "${CLAUDE_CONFIG_DIR}"

cat > "${CLAUDE_CONFIG_FILE}" << 'SETTINGS_EOF'
{
  "env": {
    "ANTHROPIC_AUTH_TOKEN": "sk-",
    "ANTHROPIC_BASE_URL": "https://api.deepseek.com/anthropic",
    "ANTHROPIC_MODEL": "deepseek-v4-pro[1m]",
    "ANTHROPIC_DEFAULT_HAIKU_MODEL": "deepseek-v4-flash[1m]",
    "API_TIMEOUT_MS": "3000000",
    "CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC": "1",
    "CLAUDE_CODE_AUTO_COMPACT_WINDOW": "1000000",
    "CLAUDE_CODE_MAX_OUTPUT_TOKENS": "32000"
  },
  "permissions": {
    "defaultMode": "auto"
  },
  "agent": "superpowers:subagent-driven-development",
  "channelsEnabled": true,
  "skipDangerousModePermissionPrompt": true,
  "autoCompactEnabled": true,
  "skipAutoPermissionPrompt": true
}
SETTINGS_EOF

# 确保配置文件全局可读（claude-code 进程需要读取）
chmod 644 "${CLAUDE_CONFIG_FILE}"

ok "Claude Code 配置已写入 ${CLAUDE_CONFIG_FILE}"

# =========================================
# 5. 显示网络信息
# =========================================
echo ""
echo "============================================"
echo "   初始化完成！"
echo "============================================"
echo ""

info "本机 IP 地址："
# 打印所有非 lo 接口的 IPv4 地址
ip -4 addr show | grep -oP '(?<=inet\s)\d+(\.\d+){3}' | grep -v '127.0.0.1' | while read -r ip; do
    echo "  → ${ip}"
done

echo ""
info "你可以通过以下方式 SSH 连接此服务器："
echo "    ssh ${TARGET_USER}@<上面任一IP>"
echo "    ssh -p ${EXTRA_SSH_PORT} ${TARGET_USER}@<上面任一IP>"
echo ""
info "验证 SSH 公钥认证（免密码）："
echo "    ssh -o PasswordAuthentication=no ${TARGET_USER}@<IP>"
echo ""
info "Claude Code 安装（在服务器上执行）："
echo "    npm install -g @anthropic-ai/claude-code"
echo ""
