#!/usr/bin/env bash
set -euo pipefail

SSHD_CONFIG="/etc/ssh/sshd_config"
BACKUP="/etc/ssh/sshd_config.backup.$(date +%Y%m%d%H%M%S)"

echo "[*] Backup sshd_config -> $BACKUP"
cp -a "$SSHD_CONFIG" "$BACKUP"

echo "[*] Ensure tunnel user exists (no shell)..."
if ! id tunnel >/dev/null 2>&1; then
  useradd -r -m -s /usr/sbin/nologin tunnel
fi

install -d -m 700 -o tunnel -g tunnel /home/tunnel/.ssh
touch /home/tunnel/.ssh/authorized_keys
chown tunnel:tunnel /home/tunnel/.ssh/authorized_keys
chmod 600 /home/tunnel/.ssh/authorized_keys

# Apply snippet idempotently (remove previous marker block if present)
BEGIN="# --- SSH TUNNEL HUB SNIPPET BEGIN ---"
END="# --- SSH TUNNEL HUB SNIPPET END ---"
if grep -qF "$BEGIN" "$SSHD_CONFIG"; then
  echo "[*] Removing existing snippet block..."
  awk -v b="$BEGIN" -v e="$END" '
    $0==b {in=1; next}
    $0==e {in=0; next}
    !in {print}
  ' "$SSHD_CONFIG" > "${SSHD_CONFIG}.tmp"
  mv "${SSHD_CONFIG}.tmp" "$SSHD_CONFIG"
fi

echo "[*] Appending hardened snippet..."
cat >> "$SSHD_CONFIG" <<'EOF'

# --- SSH TUNNEL HUB SNIPPET BEGIN ---
PermitRootLogin no
PasswordAuthentication no
KbdInteractiveAuthentication no
ChallengeResponseAuthentication no

# Default: no forwarding for normal users
AllowTcpForwarding no

# Reverse forwards must NOT be publicly reachable
GatewayPorts no

X11Forwarding no
AllowAgentForwarding no

# Better tunnel stability & logging
ClientAliveInterval 30
ClientAliveCountMax 3
LogLevel VERBOSE

# Allow forwarding ONLY for tunnel user
Match User tunnel
    AllowTcpForwarding yes
    PermitTTY no
    X11Forwarding no
    AllowAgentForwarding no
    ForceCommand echo "Tunnel-only account"
# --- SSH TUNNEL HUB SNIPPET END ---
EOF

echo "[*] Restart sshd..."
systemctl restart sshd

echo "[*] Done."
echo "    Next: ./enroll_participant.sh <name>"
