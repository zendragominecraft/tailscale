#!/usr/bin/env bash
# ZenXCloud Master VPS Setup/Fix Script
# Supports Ubuntu/Debian, standard Tailscale (with /dev/net/tun),
# and LXC userspace networking (when /dev/net/tun is unavailable).

set -Eeuo pipefail

GREEN='\033[0;32m'; YELLOW='\033[1;33m'; RED='\033[0;31m'; RESET='\033[0m'
log()  { echo -e "${GREEN}[ZenXCloud]${RESET} $*"; }
warn() { echo -e "${YELLOW}[WARNING]${RESET} $*"; }
die()  { echo -e "${RED}[ERROR]${RESET} $*" >&2; exit 1; }

trap 'die "Setup stopped at line $LINENO. Check the error above."' ERR

[[ "$EUID" -eq 0 ]] || die "Run as root: bash zenxcloud-master-fix.sh"

if ! grep -qiE 'ubuntu|debian' /etc/os-release; then
    warn "This script is intended for Ubuntu/Debian."
    read -r -p "Continue anyway? [y/N]: " answer
    [[ "$answer" =~ ^[Yy]$ ]] || exit 1
fi

clear 2>/dev/null || true
cat <<'BANNER'
==============================================
          ZENXCLOUD MASTER VPS FIX
==============================================
This script will:
  1. Update packages and install OpenSSH Server
  2. Enable root password SSH login
  3. Set/reset the root password
  4. Install Tailscale
  5. Detect TUN or LXC userspace networking
  6. Ask for your Tailscale auth key
  7. Show SSH and Tailscale connection details
==============================================
BANNER

warn "Root password SSH login is powerful. Use a strong unique password and restrict SSH access with your firewall."
read -r -p "Start setup? [y/N]: " confirm
[[ "$confirm" =~ ^[Yy]$ ]] || exit 0

export DEBIAN_FRONTEND=noninteractive

log "[1/7] Updating package lists and installing SSH prerequisites..."
apt-get update
apt-get install -y curl ca-certificates openssh-server

log "[2/7] Configuring SSH root password authentication..."
mkdir -p /run/sshd /etc/ssh/sshd_config.d
cat > /etc/ssh/sshd_config.d/99-zenxcloud.conf <<'SSHCONF'
PermitRootLogin yes
PasswordAuthentication yes
KbdInteractiveAuthentication yes
SSHCONF

log "[3/7] Set a new root password."
warn "Enter the new root password twice. The characters will not appear while typing."
passwd root

log "[4/7] Validating and enabling SSH..."
sshd -t
systemctl enable ssh
systemctl restart ssh
systemctl is-active --quiet ssh || die "SSH did not start. Inspect: journalctl -u ssh -n 50 --no-pager"

log "[5/7] Installing Tailscale if it is not already installed..."
if ! command -v tailscale >/dev/null 2>&1; then
    curl -fsSL https://tailscale.com/install.sh | sh
fi
command -v tailscale >/dev/null 2>&1 || die "Tailscale installation failed."
mkdir -p /var/lib/tailscale /run/tailscale

# Choose the networking mode based on TUN device availability.
if [[ -c /dev/net/tun ]]; then
    log "TUN device detected: configuring normal Tailscale networking."
    systemctl disable --now tailscaled-userspace.service >/dev/null 2>&1 || true
    systemctl enable tailscaled
    systemctl restart tailscaled
    sleep 2
    TS=(tailscale)
else
    warn "No /dev/net/tun device: configuring userspace networking for this LXC/container."
    warn "Userspace mode supports proxy-based access; it does not create a normal system-wide Tailscale interface."

    systemctl disable --now tailscaled.service >/dev/null 2>&1 || true
    # Stop an older manually-started daemon, if one exists.
    if pgrep -x tailscaled >/dev/null 2>&1; then
        pkill -x tailscaled || true
        sleep 1
    fi

    cat > /etc/systemd/system/tailscaled-userspace.service <<'UNIT'
[Unit]
Description=Tailscale Userspace Networking (ZenXCloud)
Wants=network-online.target
After=network-online.target

[Service]
Type=simple
RuntimeDirectory=tailscale
RuntimeDirectoryMode=0755
ExecStartPre=/usr/bin/mkdir -p /var/lib/tailscale
ExecStart=/usr/sbin/tailscaled --tun=userspace-networking --state=/var/lib/tailscale/tailscaled.state --socket=/run/tailscale/tailscaled.sock
Restart=on-failure
RestartSec=5

[Install]
WantedBy=multi-user.target
UNIT

    [[ -x /usr/sbin/tailscaled ]] || die "tailscaled binary not found at /usr/sbin/tailscaled."
    systemctl daemon-reload
    systemctl enable --now tailscaled-userspace.service
    sleep 2
    TS=(tailscale --socket=/run/tailscale/tailscaled.sock)
fi

log "[6/7] Enter your Tailscale auth key."
warn "Create a fresh key in the Tailscale admin console. Never post it publicly or commit it to GitHub."
read -r -s -p "Tailscale auth key: " TSKEY
printf '\n'
[[ -n "$TSKEY" ]] || die "No Tailscale auth key was entered."
if ! "${TS[@]}" up --auth-key="$TSKEY"; then
    unset TSKEY
    die "Tailscale login failed. Check the key and service logs."
fi
unset TSKEY

log "[7/7] Checking services and displaying connection information..."
echo
echo "--------------- SSH ----------------------"
printf 'SSH service: '
systemctl is-active ssh || true
ss -lntp 2>/dev/null | grep -E 'LISTEN.+:22([[:space:]]|$)' || warn "Could not confirm SSH is listening on port 22."

echo
echo "------------- TAILSCALE ------------------"
"${TS[@]}" status || true
echo
echo "Tailscale IPv4 address:"
"${TS[@]}" ip -4 || true

echo
echo "=============================================="
log "ZENXCLOUD MASTER VPS FIX COMPLETED"
echo "SSH username : root"
echo "SSH port     : 22"
echo "SSH password: the password you just created"
echo "=============================================="
if [[ ! -c /dev/net/tun ]]; then
    warn "Userspace networking is enabled. For ordinary device-wide Tailscale connectivity, ask your LXC provider to enable /dev/net/tun."
fi
