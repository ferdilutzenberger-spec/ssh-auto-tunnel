# SSH Tunnel Hub — automatische Enrollment + Logging/Monitoring am Server

Dieses Repo liefert:
- Reverse-SSH-Tunnel für X Teilnehmer (Clients hinter NAT, dynamische IPs)
- Server speichert **keine Daten** (nur Keys/Logs/Monitoring)
- Vollautomatisches Enrollment (Server erzeugt Key + Client-Bundle ZIP)
- Monitoring/Logging läuft **auf dem Server** (Docker Compose: Prometheus + Grafana + Loki + Promtail + Node Exporter + Blackbox)

## Server: Setup (einmalig)

```bash
cd server
sudo ./apply_server_hardening.sh
sudo ./install_monitoring_stack.sh   # optional, aber empfohlen
```

## Teilnehmer hinzufügen (vollautomatisch)

Auf dem Server:
```bash
cd server
sudo ./enroll_participant.sh p01
```

Das erzeugt eine Datei wie:
- `./out/p01-client-bundle.zip`

Diese ZIP auf den Client kopieren, entpacken und installieren:
```bash
unzip p01-client-bundle.zip
cd p01-client-bundle
sudo ./install.sh
```

Der Client verbindet sich danach automatisch (systemd + autossh).

## Nutzung

### Von Teilnehmer p02 zu p01 (via Server)
```bash
ssh -J tunnel@SERVER_IP -p 2201 user@localhost
```

### rsync via Server
Siehe `client/examples/rsync_via_bastion.sh`

## Monitoring (Server)

- Grafana: http://127.0.0.1:3000 (Default: admin/admin)
- Prometheus: http://127.0.0.1:9090
- Loki: http://127.0.0.1:3100

Dashboards:
- Node Exporter (Server Health)
- SSH Tunnel TCP Probes (Blackbox Exporter): prüft `127.0.0.1:22xx` Ports auf dem Server
- SSHD Logs in Grafana via Loki (auth.log / journald via promtail)

### Sicherheit: Lokale Container-Ports

Die Docker-Container-Ports sind **nur auf 127.0.0.1 gebunden** — also nur vom Server selbst erreichbar:
- Grafana: `127.0.0.1:3000`
- Prometheus: `127.0.0.1:9090`
- Blackbox: `127.0.0.1:9115`
- Loki: `127.0.0.1:3100`

Wenn du von außen auf die UIs zugreifen möchtest, nutze einen **SSH-Tunnel**:

```bash
# Grafana von außen erreichbar machen
ssh -L 3000:127.0.0.1:3000 user@SERVER_IP

# Dann im Browser: http://localhost:3000
```

Das ist sicherer als direkte Exposition im Netz und verhindert unerwünschte Zugriffe auf die Monitoring-Interfaces.

**Wichtig für produktiv:**
- Grafana-Passwort ändern (`admin` ist Default)
- SSH Tunnel verwenden statt direktem Netzwerkzugriff
- Optional: Firewall-Regeln setzen für zusätzliche Defense-in-Depth
