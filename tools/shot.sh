#!/bin/bash
# shot.sh NAME [scale] : screenshot of Ubuntu Touch -> logs/NAME.png (wakes the display first)
P=/c/claude/tab_m10_ubuntu_touch
$P/tools/ut.sh 'powerd-cli display on >/dev/null 2>&1 & sleep 2; sudo mirscreencast -m /run/mir_socket -n 1 -f /tmp/shot.raw >/dev/null 2>&1; sudo chmod 644 /tmp/shot.raw; kill %1 2>/dev/null; true'
scp -q -i $P/keys/ut_ed25519 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR phablet@10.15.19.82:/tmp/shot.raw $P/logs/$1.raw
cmd.exe //c "wsl -d Debian -u pmos -- python3 /mnt/c/claude/tab_m10_ubuntu_touch/tools/raw2png.py /mnt/c/claude/tab_m10_ubuntu_touch/logs/$1.raw /mnt/c/claude/tab_m10_ubuntu_touch/logs/$1.png 1200 1920 ${2:-3}"
rm -f $P/logs/$1.raw
