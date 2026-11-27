#!/bin/bash
# ui.sh NAME 'utouch actions' [scale]: wake + unlock Ubuntu Touch, run touch actions, screenshot to logs/NAME.png
P=/c/claude/tab_m10_ubuntu_touch
O="-i $P/keys/ut_ed25519 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR"
scp -q $O $P/tools/utouch.py phablet@10.15.19.82:/tmp/utouch.py
$P/tools/ut.sh "export XDG_RUNTIME_DIR=/run/user/32011 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/32011/bus
powerd-cli display on >/dev/null 2>&1 & sleep 2
gdbus call --session --dest com.lomiri.LomiriGreeter --object-path /com/lomiri/LomiriGreeter --method com.lomiri.LomiriGreeter.HideGreeter >/dev/null 2>&1; sleep 1.5
[ -n \"$2\" ] && sudo python3 /tmp/utouch.py $2
sleep 1; sudo mirscreencast -m /run/mir_socket -n 1 -f /tmp/shot.raw >/dev/null 2>&1; sudo chmod 644 /tmp/shot.raw; kill %1 2>/dev/null; true"
scp -q $O phablet@10.15.19.82:/tmp/shot.raw $P/logs/$1.raw
cmd.exe //c "wsl -d Debian -u pmos -- python3 /mnt/c/claude/tab_m10_ubuntu_touch/tools/raw2png.py /mnt/c/claude/tab_m10_ubuntu_touch/logs/$1.raw /mnt/c/claude/tab_m10_ubuntu_touch/logs/$1.png 1200 1920 ${3:-2}"
rm -f $P/logs/$1.raw
