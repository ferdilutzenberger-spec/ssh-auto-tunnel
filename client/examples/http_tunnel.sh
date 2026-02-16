#!/usr/bin/env bash
# Publish local HTTP service to server localhost only:
# local service: localhost:8080 -> server:127.0.0.1:18080
SERVER="SERVER_IP"
ssh -N -R 18080:localhost:8080 tunnel@"${SERVER}"
