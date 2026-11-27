#!/bin/bash
# tn.sh 'CMD' [seconds] : run CMD in the Halium initrd telnet shell (192.168.2.15)
exec 3<>/dev/tcp/${TN_HOST:-192.168.2.15}/${TN_PORT:-23} || exit 1
sleep 0.5
printf '%s\nexit\n' "$1" >&3
timeout ${2:-8} cat <&3 | tr -d '\r' | LC_ALL=C sed 's/\xff[\xfb-\xfe].//g'
