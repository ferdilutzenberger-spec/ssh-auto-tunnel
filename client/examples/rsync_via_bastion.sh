#!/usr/bin/env bash
# Example: rsync to participant p01 via server.
# p01 reverse port on server: 2201

SERVER="SERVER_IP"
TARGET_PORT="2201"
TARGET_USER="user"
TARGET_PATH="/data/target/"
LOCAL_PATH="/data/source/"

rsync -avz --delete   -e "ssh -J tunnel@${SERVER} -p ${TARGET_PORT}"   "${LOCAL_PATH}"   "${TARGET_USER}@localhost:${TARGET_PATH}"
