#!/bin/bash
# Build ubuntu-userdata.img: a sparse ext4 image for `fastboot flash userdata`
# holding rootfs.img (Ubuntu Touch) and android-rootfs.img (Halium 9 system).
# The Halium initrd grows the filesystem to the whole partition at first boot.
# Must run as root (loop mount).
#   SSH_PUBKEY=file  (debug) authorized_keys for phablet
# Output: $OUT/ubuntu-userdata.img
. "$(dirname "$0")/env.sh"
[ "$(id -u)" = 0 ] || die "run as root"
[ -f "$WORK/rootfs.img" ] || die "run scripts/build-rootfs.sh first"
RAW=$WORK/userdata.raw
MNT=$WORK/mnt-userdata
mkdir -p "$MNT"
cleanup() { mountpoint -q "$MNT" && umount "$MNT"; true; }
trap cleanup EXIT

log "Halium android-rootfs.img"
H=$WORK/halium; rm -rf "$H"; mkdir -p "$H"
tar xJf "$(input halium_halium_arm64.tar.xz)" -C "$H" system/var/lib/lxc/android/android-rootfs.img
ANDROID=$H/system/var/lib/lxc/android/android-rootfs.img

# rootfs + android + 400 MB headroom
need=$(( ( $(stat -c %s "$WORK/rootfs.img") + $(stat -c %s "$ANDROID") ) / 1048576 + 400 ))
rm -f "$RAW"; truncate -s "${need}M" "$RAW"
# features the 4.9 kernel and the initrd's e2fsprogs 1.43 understand (newer
# defaults such as orphan_file or metadata_csum_seed make the first-boot
# resize2fs fail, so the filesystem would stay at the image size)
mkfs.ext4 -q -F -L userdata -m 0 -O none,has_journal,ext_attr,resize_inode,dir_index,filetype,extent,flex_bg,sparse_super,large_file,huge_file,dir_nlink,extra_isize "$RAW"
mount -o loop "$RAW" "$MNT"
cp --sparse=always "$WORK/rootfs.img" "$MNT/rootfs.img"
cp --sparse=always "$ANDROID" "$MNT/android-rootfs.img"
if [ -n "${SSH_PUBKEY:-}" ]; then
	install -d -o 32011 -g 32011 -m 700 "$MNT/user-data" "$MNT/user-data/phablet" "$MNT/user-data/phablet/.ssh"
	install -o 32011 -g 32011 -m 600 "$SSH_PUBKEY" "$MNT/user-data/phablet/.ssh/authorized_keys"
fi
df -h "$MNT" | tail -1
umount "$MNT"
e2fsck -fy "$RAW" >/dev/null 2>&1 || true

log "sparse image"
img2simg "$RAW" "$OUT/ubuntu-userdata.img"
rm -f "$RAW"
ls -l "$OUT/ubuntu-userdata.img"
