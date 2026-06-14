# Linux 服务器初始化设置

一行命令完成 Ubuntu/Debian 服务器的 SSH 配置 + Claude Code 全局配置。

## 前置条件

- **操作系统**: Ubuntu 20.04+ / Debian 11+（apt 包管理器）
- **网络**: 能访问 GitHub 和外网
- **权限**: 服务器本地终端已登录，用户有 `sudo` 权限

## 使用方法

### 方式一：curl 一键运行（推荐）

在服务器的本地终端执行：

```bash
curl -fsSL https://raw.githubusercontent.com/realpkuasule/linux-server-setup/main/setup.sh | sudo bash
```

### 方式二：wget 运行

```bash
wget -qO- https://raw.githubusercontent.com/realpkuasule/linux-server-setup/main/setup.sh | sudo bash
```

### 方式三：手动下载执行

```bash
git clone https://github.com/realpkuasule/linux-server-setup.git
cd linux-server-setup
sudo bash setup.sh
```

## 脚本做了什么

| 步骤 | 内容 |
|------|------|
| **1. SSH 服务** | 安装 openssh-server，设置开机自启，确认运行状态 |
| **2. 防火墙** | 安装/配置 UFW，放行 22 和 2222 端口 |
| **3. SSH 公钥** | 将你的 ed25519 公钥写入 `~/.ssh/authorized_keys`（幂等，不会重复写入） |
| **4. Claude Code 配置** | 写入全局配置到 `/etc/claude-code/managed-settings.json` |
| **5. 显示 IP** | 打印本机所有 IP 地址，方便远程连接 |

## 脚本特性

- **幂等**：多次运行安全，已完成的步骤会自动跳过
- **错误处理**：任何步骤失败都会中止并提示
- **中文输出**：每步有清晰的颜色标注（INFO/OK/WARN/FAIL）
- **仅支持 apt**：适配 Ubuntu/Debian 系；CentOS/RHEL 需自行适配

## 托管到 GitHub

```bash
# 1. 在 GitHub 网页上创建一个新仓库（例如 linux-server-setup）

# 2. 初始化本地仓库并推送
cd "/path/to/脚本所在目录"
git init
git add setup.sh README.md
git commit -m "init: Linux 服务器初始化脚本"
git branch -M main
git remote add origin https://github.com/realpkuasule/linux-server-setup.git
git push -u origin main
```

推送后，脚本的 raw URL 格式为：
```
https://raw.githubusercontent.com/realpkuasule/linux-server-setup/main/setup.sh
```

## 自定义

在运行前，你可以根据自己需要修改 `setup.sh` 顶部的变量：

```bash
SSH_PORT=22          # 默认 SSH 端口
EXTRA_SSH_PORT=2222  # 额外放行的 SSH 端口
PUBKEY="ssh-ed25519 AAAAC3NzaC..."  # 替换为你的公钥
```

## 完成之后

在另一台电脑上验证免密登录：

```bash
ssh morganliu@<服务器IP>
```

在服务器上安装 Claude Code：

```bash
npm install -g @anthropic-ai/claude-code
```
