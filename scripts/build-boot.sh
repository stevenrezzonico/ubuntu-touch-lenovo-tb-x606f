#!/bin/bash
# Build halium-boot.img (goes into the `boot` partition).
# Layout as the stock boot image: header v2, kernel = Image.gz with the DTB
# appended, dtb section = same DTB. Ramdisk = Halium initrd + ramdisk-overlay/.
# Needs: build-kernel.sh output, mkbootimg (AOSP, header v2 support).
# Output: $OUT/halium-boot.img
. "$(dirname "$0")/env.sh"
K=$OUT/kernel
[ -f "$K/Image.gz-dtb" ] || die "run scripts/build-kernel.sh first"
# cpuidle.off=1: MCDI (MediaTek idle) crashes this kernel on the A10 firmware
CMDLINE="bootopt=64S3,32N2,64N2 buildvariant=userdebug cpuidle.off=1 ${EXTRA_CMDLINE:-}"

R=$WORK/ramdisk; rm -rf "$R"; mkdir -p "$R/overlay"
cp -r "$ROOT/ramdisk-overlay/." "$R/overlay/"
find "$R/overlay" -type f -exec chmod 755 {} +
find "$R/overlay" -type d -exec chmod 755 {} +
cp "$(input initrd.img-touch-arm64)" "$R/ramdisk.img"
# second gzip member with the overlay (the kernel unpacks concatenated archives)
( cd "$R/overlay" && find . | LC_ALL=C sort | cpio -o -H newc -R 0:0 --quiet | gzip -n >> "$R/ramdisk.img" )

mkbootimg --header_version 2 --pagesize 2048 \
	--base 0x40000000 --kernel_offset 0x00080000 --ramdisk_offset 0x11b00000 \
	--second_offset 0x00f00000 --tags_offset 0x07880000 --dtb_offset 0x07880000 \
	--kernel "$K/Image.gz-dtb" --ramdisk "$R/ramdisk.img" --dtb "$K/tbx606.dtb" \
	--cmdline "$CMDLINE" -o "$OUT/halium-boot.img"
log "halium-boot.img: kernel $(cat "$K/kernel.release"), cmdline: $CMDLINE"
ls -l "$OUT/halium-boot.img"
