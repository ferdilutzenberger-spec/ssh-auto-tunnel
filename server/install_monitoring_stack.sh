#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/monitoring"

echo "[*] Installing prerequisites..."
if ! command -v docker >/dev/null 2>&1; then
  echo "Docker not found. Please install Docker + Docker Compose plugin, then re-run."
  exit 1
fi

# Ensure node_exporter textfile collector dir exists on host
sudo mkdir -p /var/lib/node_exporter/textfile_collector
sudo chmod 755 /var/lib/node_exporter/textfile_collector

echo "[*] Generating initial tunnel target list..."
./generate_targets.sh || true

echo "[*] Starting monitoring stack..."
docker compose up -d

echo
echo "[*] Monitoring up."
echo "    Grafana   : http://SERVER_IP:3000 (admin/admin)"
echo "    Prometheus: http://SERVER_IP:9090"
echo "    Loki      : http://SERVER_IP:3100"
echo
echo "[*] Tip: run ./monitoring/generate_targets.sh after adding participants (or set up a cron)."

echo "[*] Installing systemd timer for automatic target refresh..."
INSTALL_BASE="/opt/ssh-tunnel-hub"
sudo mkdir -p "$INSTALL_BASE"
sudo cp -r "$(dirname "$0")/../." "$INSTALL_BASE/"

sudo cp "$(dirname "$0")/../systemd/tunnel-target-refresh.service" /etc/systemd/system/
sudo cp "$(dirname "$0")/../systemd/tunnel-target-refresh.timer" /etc/systemd/system/

sudo systemctl daemon-reload
sudo systemctl enable --now tunnel-target-refresh.timer

echo "[*] Auto-refresh timer enabled (every 2 minutes)."
