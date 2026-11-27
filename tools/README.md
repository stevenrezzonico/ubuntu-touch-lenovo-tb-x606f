# Development helpers

Bench tools used during the port, for a **debug image**: `DEBUG=1` rootfs, plus an
SSH key baked in with `SSH_PUBKEY`. They expect the repository at
`/c/claude/tab_m10_ubuntu_touch` (Git Bash on Windows) and a key in `keys/`,
which is not in the repository. Adjust the paths for your setup.

| Tool | Purpose |
|---|---|
| `ut.sh 'CMD'` | Run CMD on the tablet over USB networking (phablet@10.15.19.82, passwordless sudo in debug images) |
| `tn.sh 'CMD'` | Run CMD in the Halium initrd's panic telnet shell (192.168.2.15) |
| `shot.sh NAME` | Screenshot through `mirscreencast` → `logs/NAME.png` |
| `ui.sh NAME 'actions'` | Wake and unlock, inject touches (`utouch.py`), then take a screenshot |
| `utouch.py` | Tap and swipe through `/dev/uinput`, run on the tablet |
| `raw2png.py`, `rawcrop.py` | Convert raw RGBA framebuffer dumps |
| `scp-extract.py` | Split an `scp1` partition dump into SCP loader and firmware (only for booting from `recovery`, see docs/porting-notes.md) |
