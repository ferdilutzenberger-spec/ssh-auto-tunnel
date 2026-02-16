#!/usr/bin/env bash
set -euo pipefail

NAME="${1:-}"
if [[ -z "$NAME" ]]; then
  echo "Usage: $0 <participant_name>"
  exit 1
fi

AUTH="/home/tunnel/.ssh/authorized_keys"
BASE_DIR="/etc/ssh/tunnel_participants"
OUT_DIR="$(dirname "$0")/out"
PORT_BASE=2201
PORT_MAX=2299

mkdir -p "$OUT_DIR"
install -d -m 700 -o root -g root "$BASE_DIR"

if ! id tunnel >/dev/null 2>&1; then
  echo "Error: tunnel user missing. Run apply_server_hardening.sh first."
  exit 1
fi

# Find next free port by scanning existing permitlisten entries
USED_PORTS="$(grep -oE 'permitlisten="127\.0\.0\.1:[0-9]+"' "$AUTH" 2>/dev/null | grep -oE '[0-9]+' || true)"
pick_port() {
  for ((p=PORT_BASE; p<=PORT_MAX; p++)); do
    if ! echo "$USED_PORTS" | grep -qE "^${p}$"; then
      echo "$p"
      return 0
    fi
  done
  return 1
}

PORT="$(pick_port)" || { echo "No free port in ${PORT_BASE}-${PORT_MAX}"; exit 1; }

P_DIR="${BASE_DIR}/${NAME}"
if [[ -e "$P_DIR" ]]; then
  echo "Error: participant already exists at $P_DIR"
  exit 1
fi
install -d -m 700 -o root -g root "$P_DIR"

KEY_PRIV="${P_DIR}/tunnel_key"
KEY_PUB="${P_DIR}/tunnel_key.pub"

echo "[*] Generating keypair for ${NAME}..."
ssh-keygen -t ed25519 -f "$KEY_PRIV" -N "" -C "${NAME}@ssh-tunnel-hub" >/dev/null
chmod 600 "$KEY_PRIV"
chmod 644 "$KEY_PUB"

PUBKEY="$(cat "$KEY_PUB")"

# Add restricted key line
# NOTE: permitlisten requires newer OpenSSH. If unsupported, you can remove it safely because GatewayPorts no prevents public exposure.
LINE="restrict,permitlisten=\"127.0.0.1:${PORT}\" ${PUBKEY}"

echo "[*] Adding key to ${AUTH} (port ${PORT})..."
install -d -m 700 -o tunnel -g tunnel /home/tunnel/.ssh
touch "$AUTH"
chown tunnel:tunnel "$AUTH"
chmod 600 "$AUTH"
echo "$LINE" >> "$AUTH"

# Build client bundle
BUNDLE_DIR="$(mktemp -d)"
mkdir -p "${BUNDLE_DIR}/${NAME}-client-bundle"

# install script for client
cat > "${BUNDLE_DIR}/${NAME}-client-bundle/install.sh" <<EOF
#!/usr/bin/env bash
set -euo pipefail

if ! command -v autossh >/dev/null 2>&1; then
  echo "[*] Installing autossh..."
  if command -v apt >/dev/null 2>&1; then
    sudo apt update && sudo apt install -y autossh
  elif command -v dnf >/dev/null 2>&1; then
    sudo dnf install -y autossh
  elif command -v yum >/dev/null 2>&1; then
    sudo yum install -y autossh
  else
    echo "Install autossh manually, then re-run."
    exit 1
  fi
fi

INSTALL_DIR="/etc/reverse-tunnel"
sudo mkdir -p "\$INSTALL_DIR"
sudo chmod 700 "\$INSTALL_DIR"

# Copy key
sudo install -m 600 tunnel_key "\$INSTALL_DIR/tunnel_key"

# Config
sudo install -m 600 reverse-tunnel.env "\$INSTALL_DIR/reverse-tunnel.env"

# Service
sudo install -m 644 reverse-tunnel.service /etc/systemd/system/reverse-tunnel.service

sudo systemctl daemon-reload
sudo systemctl enable --now reverse-tunnel.service

echo "[*] Installed. Check:"
echo "    systemctl status reverse-tunnel"
echo "    journalctl -u reverse-tunnel -f"
EOF

chmod +x "${BUNDLE_DIR}/${NAME}-client-bundle/install.sh"

# service template (single service)
cat > "${BUNDLE_DIR}/${NAME}-client-bundle/reverse-tunnel.service" <<'EOF'
[Unit]
Description=Reverse SSH Tunnel to Hub
After=network-online.target
Wants=network-online.target

[Service]
Environment="AUTOSSH_GATETIME=0"
EnvironmentFile=/etc/reverse-tunnel/reverse-tunnel.env
ExecStart=/usr/bin/autossh -M 0 -N   -o ServerAliveInterval=30   -o ServerAliveCountMax=3   -o ExitOnForwardFailure=yes   -p ${SERVER_PORT}   -i /etc/reverse-tunnel/tunnel_key   -R ${REVERSE_PORT}:localhost:22   ${SERVER_USER}@${SERVER_HOST}
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
EOF

# env file with placeholders that user edits on client
cat > "${BUNDLE_DIR}/${NAME}-client-bundle/reverse-tunnel.env" <<EOF
# Edit SERVER_HOST if needed:
SERVER_HOST=SERVER_IP_OR_DNS
SERVER_USER=tunnel
SERVER_PORT=22
REVERSE_PORT=${PORT}
EOF

# copy private key into bundle
cp -a "$KEY_PRIV" "${BUNDLE_DIR}/${NAME}-client-bundle/tunnel_key"

# add a small README for client
cat > "${BUNDLE_DIR}/${NAME}-client-bundle/README.txt" <<EOF
Client bundle for participant: ${NAME}

1) Edit reverse-tunnel.env and set SERVER_HOST to your hub server (IP/DNS).
2) Run: sudo ./install.sh

This will create a reverse SSH tunnel:
- Server side: 127.0.0.1:${PORT} -> this client's port 22
EOF

ZIP_OUT="${OUT_DIR}/${NAME}-client-bundle.zip"
echo "[*] Creating client bundle zip: ${ZIP_OUT}"
( cd "${BUNDLE_DIR}" && zip -qr "$ZIP_OUT" "${NAME}-client-bundle" )

rm -rf "${BUNDLE_DIR}"

echo
echo "[*] Enrolled ${NAME}"
echo "    Reverse port on server (localhost only): ${PORT}"
echo "    Client bundle: ${ZIP_OUT}"
echo "    Tip: Monitoring will probe 127.0.0.1:${PORT} on server."
