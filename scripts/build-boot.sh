#!/bin/bash
# Build halium-boot.img (goes into the `boot` partition).
# Layout as the stock boot image: header v2, kernel = Image.gz with the DTB
# appended, dtb section = same DTB. Ramdisk = Halium initrd + ramdisk-overlay/.
# Needs: build-kernel.sh output, mkbootimg (AOSP, header v2 support).
# Output: $OUT/halium-boot.img
. "$(dirname "$0")/env.sh"
K=$OUT/kernel
[ -f "$K/Image.gz-dtb" ] || die "run scripts/build-kernel.sh first"
# No cpuidle.off=1 any more: kernel patch 0002 fixes the MCDI crash; MCDI
# (CPU deep idle) itself is switched on after boot by tbx606-mcdi.service.
CMDLINE="bootopt=64S3,32N2,64N2 buildvariant=userdebug ${EXTRA_CMDLINE:-}"

R=$WORK/ramdisk; rm -rf "$R"; mkdir -p "$R/overlay"
cp -r "$ROOT/ramdisk-overlay/." "$R/overlay/"
find "$R/overlay" -type f -exec chmod 755 {} +
find "$R/overlay" -type d -exec chmod 755 {} +
cp "$(input initrd.img-touch-arm64)" "$R/ramdisk.img"

# userdata mount options. The initrd mounts it "discard,data=journal" (a 2014
# workaround, LP #1387214): every write goes to the disk twice, and online
# discard stalls writes on eMMC. Use ext4's default data=ordered plus noatime;
# fstrim.timer trims weekly instead. The patched script goes into the overlay
# archive, which is unpacked after the initrd and replaces the original.
mkdir -p "$R/x" "$R/overlay/scripts"
( cd "$R/x" && gzip -dc "$R/ramdisk.img" | cpio -id --quiet scripts/halium )
sed -e 's|^\(\s*\)\[ `blkid $path -o value -s TYPE` = "ext4" \] && OPTIONS="data=journal,"$|\1OPTIONS=""  # tbx606: data=ordered (ext4 default)|' \
	-e 's|^\(\s*\)mount -o discard,$OPTIONS $path /tmpmnt$|\1mount -o noatime $path /tmpmnt  # tbx606: no online discard|' \
	"$R/x/scripts/halium" > "$R/overlay/scripts/halium"
grep -q 'tbx606: data=ordered' "$R/overlay/scripts/halium" && grep -q 'tbx606: no online discard' "$R/overlay/scripts/halium" ||
	die "initrd scripts/halium changed: userdata mount patch did not apply"
chmod 755 "$R/overlay/scripts"; chmod 644 "$R/overlay/scripts/halium"; rm -rf "$R/x"
# second gzip member with the overlay (the kernel unpacks concatenated archives)
( cd "$R/overlay" && find . | LC_ALL=C sort | cpio -o -H newc -R 0:0 --quiet | gzip -n >> "$R/ramdisk.img" )

mkbootimg --header_version 2 --pagesize 2048 \
	--base 0x40000000 --kernel_offset 0x00080000 --ramdisk_offset 0x11b00000 \
	--second_offset 0x00f00000 --tags_offset 0x07880000 --dtb_offset 0x07880000 \
	--kernel "$K/Image.gz-dtb" --ramdisk "$R/ramdisk.img" --dtb "$K/tbx606.dtb" \
	--cmdline "$CMDLINE" -o "$OUT/halium-boot.img"
log "halium-boot.img: kernel $(cat "$K/kernel.release"), cmdline: $CMDLINE"
ls -l "$OUT/halium-boot.img"
