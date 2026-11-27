#!/bin/bash
# ut.sh 'CMD' : run CMD on the tablet's Ubuntu Touch over USB networking (phablet, sudo -n available)
ssh -i /c/claude/tab_m10_ubuntu_touch/keys/ut_ed25519 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
    -o LogLevel=ERROR -o ConnectTimeout=8 phablet@${UT_HOST:-10.15.19.82} "$1"
