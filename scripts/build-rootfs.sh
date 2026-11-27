#!/bin/bash
# Build the Ubuntu Touch 24.04 root filesystem image (ext4): UBports rootfs +
# the X606 port's device overlay + rootfs-overlay/. Must run as root (loop mount).
#   DEBUG=1  bring-up access: passwordless sudo for phablet, adbd without
#            host key check, sshd enabled. Never for published images.
# Output: $WORK/rootfs.img
. "$(dirname "$0")/env.sh"
[ "$(id -u)" = 0 ] || die "run as root"
IMG=$WORK/rootfs.img
MNT=$WORK/mnt-rootfs
SIZE=${ROOTFS_SIZE:-5000M}
mkdir -p "$MNT"
mountpoint -q "$MNT" && umount "$MNT"
cleanup() { mountpoint -q "$MNT" && umount "$MNT"; true; }
trap cleanup EXIT

rm -f "$IMG"; truncate -s "$SIZE" "$IMG"
mkfs.ext4 -q -F -L ut-rootfs -O none,has_journal,ext_attr,resize_inode,dir_index,filetype,extent,flex_bg,sparse_super,large_file,huge_file,dir_nlink,extra_isize "$IMG"  # see build-userdata.sh
mount -o loop "$IMG" "$MNT"
log "unpack UBports 24.04 rootfs"
tar xpzf "$(input ubuntu-touch-24.04-android9plus-rootfs-arm64.tar.gz)" --numeric-owner -C "$MNT"

# Port overlay (all root-owned), minus its 32 MB recovery image and its
# vndservicemanager: that one is linked against a newer libbinder
# (BnServiceManager::onTransact) than the Halium 9 system image has, so it
# crash-looped every 5 s. The stock one in the A9 vendor partition works.
# --keep-directory-symlink: the overlay has real lib/ etc. dirs that must not
# replace the rootfs's /lib -> usr/lib symlinks.
log "device overlay (lenovo-x606 port)"
PO=$WORK/port-overlay; rm -rf "$PO"; mkdir -p "$PO"
tar xzf "$(input lenovo-x606-3d80035.tar.gz)" -C "$PO" --strip-components=1
tar -C "$PO/overlay/system" --exclude=recovery.img --exclude=usr/share/halium-overlay/vendor/bin/vndservicemanager --owner=0 --group=0 -cf - . |
	tar -C "$MNT" --keep-directory-symlink --no-overwrite-dir -xf -

log "our fixes (rootfs-overlay/)"
tar -C "$ROOT/rootfs-overlay" --exclude=README --owner=0 --group=0 --mode='u=rwX,go=rX' -cf - . |
	tar -C "$MNT" --keep-directory-symlink --no-overwrite-dir -xf -

# The MTK audio HAL ignores stream volume -> software volume in PulseAudio
sed -i 's/^\(load-module module-droid-card[-0-9]* .*\)$/\1 hw_volume=false/; s/ hw_volume=false\(.*\) hw_volume=false/ hw_volume=false\1/' "$MNT/etc/pulse/touch.pa"
grep -q 'module-droid-card.*hw_volume=false' "$MNT/etc/pulse/touch.pa" || die "touch.pa: hw_volume patch did not apply"

# Our units: Waydroid fix (rootfs-overlay/usr/libexec/tbx606/waydroid-fix), CPU deep idle
for u in tbx606-waydroid-fix.path tbx606-waydroid-fix.service tbx606-mcdi.service; do
	ln -sf /usr/lib/systemd/system/$u "$MNT/etc/systemd/system/multi-user.target.wants/$u"
done
mkdir -p "$MNT/etc/systemd/system/waydroid-container.service.wants"
ln -sf /usr/lib/systemd/system/tbx606-waydroid-tz.service "$MNT/etc/systemd/system/waydroid-container.service.wants/"

# Services without hardware on the Wi-Fi tablet: NFC daemon (no NFC chip) and
# the MMS service (no modem). ofono stays: Lomiri's indicators query it.
ln -sf /dev/null "$MNT/etc/systemd/system/nfcd.service"
mkdir -p "$MNT/etc/systemd/user"
ln -sf /dev/null "$MNT/etc/systemd/user/nuntium.service"

# Update channel description, as UBports' prepare-fake-ota.sh writes it.
# Without build_number, apparmor.service fails its pre-start check
# (wipe-aa-cache-on-channel-switch.py) and no AppArmor profile loads at boot.
mkdir -p "$MNT/etc/system-image/config.d"
cat > "$MNT/etc/system-image/channel.ini" <<EOT
[service]
base: system-image.ubports.com
http_port: 80
https_port: 443
channel: utnext/arm64/android9plus/daily
device: lenovo-X606
build_number: 1
EOT
ln -sf ../client.ini "$MNT/etc/system-image/config.d/00_default.ini"
ln -sf ../channel.ini "$MNT/etc/system-image/config.d/01_channel.ini"

if [ "${DEBUG:-0}" = 1 ]; then
	log "DEBUG image: bring-up access enabled"
	install -m 440 /dev/stdin "$MNT/etc/sudoers.d/tbx606-debug" <<EOT
# tbx606 debug image only
phablet ALL=(ALL) NOPASSWD: ALL
EOT
	printf 'ADBD_SECURE=0\n' > "$MNT/etc/default/adbd"
	ln -sf /lib/systemd/system/ssh.service "$MNT/etc/systemd/system/multi-user.target.wants/ssh.service"
fi

echo "tbx606 Ubuntu Touch 24.04 image ${BUILD_ID:-local} built $(date -u +%F)${DEBUG:+ (debug=$DEBUG)}" > "$MNT/etc/tbx606-image"
[ -x "$MNT/sbin/init" ] || [ -L "$MNT/sbin/init" ] || die "/sbin/init missing (overlay replaced a symlink?)"
[ "$(stat -c %a "$MNT")" = 755 ] || die "/ has mode $(stat -c %a "$MNT")"
df -h "$MNT" | tail -1
umount "$MNT"
e2fsck -fy "$IMG" >/dev/null 2>&1 || true
ls -l "$IMG"
