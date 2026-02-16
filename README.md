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

- Grafana: http://SERVER_IP:3000 (Default: admin/admin)
- Prometheus: http://SERVER_IP:9090
- Loki: http://SERVER_IP:3100

Dashboards:
- Node Exporter (Server Health)
- SSH Tunnel TCP Probes (Blackbox Exporter): prüft `127.0.0.1:22xx` Ports auf dem Server
- SSHD Logs in Grafana via Loki (auth.log / journald via promtail)

Hinweis: Für produktiv bitte Grafana-Passwort ändern und ggf. Monitoring-Ports per Firewall einschränken.
