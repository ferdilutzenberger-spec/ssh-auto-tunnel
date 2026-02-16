#!/usr/bin/env bash
# Local SOCKS5 proxy via server (internet exit = server).
# Opens localhost:1080 on this machine.
SERVER="SERVER_IP"
ssh -N -D 1080 tunnel@"${SERVER}"
