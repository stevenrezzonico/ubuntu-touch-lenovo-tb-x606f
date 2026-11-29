#!/bin/bash
# Build the kernel (Image.gz + device tree) for the TB-X606F.
# Source: the X606 Halium kernel (Lenovo Android 9 tree) + kernel/patches,
# config: Lenovo defconfig + kernel/ut.fragment. Toolchain: AOSP clang-4691093
# and gcc 4.9 (the same binaries Lenovo ships in its kernel source release).
# Needs libtinfo.so.5 (Ubuntu 22.04: libtinfo5) for this old clang.
# Output: $OUT/kernel/{Image.gz-dtb,tbx606.dtb,config,kernel.release}
. "$(dirname "$0")/env.sh"
SRC=$WORK/kernel
TC=$WORK/toolchain
KO=$WORK/kernel-out
DEST=$OUT/kernel
mkdir -p "$TC" "$KO" "$DEST"

if [ ! -f "$TC/.done" ]; then
	log "unpack toolchain"
	rm -rf "$TC"; mkdir -p "$TC/clang" "$TC/gcc"
	tar xzf "$(input aosp-clang-4691093.tar.gz)" -C "$TC/clang"
	tar xzf "$(input aosp-gcc-aarch64-linux-android-4.9.tar.gz)" -C "$TC/gcc"
	touch "$TC/.done"
fi
if [ ! -f "$SRC/.done" ]; then
	log "unpack kernel source and apply patches"
	rm -rf "$SRC"; mkdir -p "$SRC"
	tar xzf "$(input kernel-lenovo-x606-46e7fe0b3.tar.gz)" -C "$SRC" --strip-components=1
	for p in "$ROOT"/kernel/patches/*.patch; do
		echo "  $(basename "$p")"
		patch -d "$SRC" -p1 -s --no-backup-if-mismatch < "$p"
	done
	touch "$SRC/.done"
fi

CLANG=$TC/clang/bin/clang.real
"$CLANG" --version >/dev/null 2>&1 || die "$CLANG does not run (missing libtinfo.so.5? set LD_LIBRARY_PATH)"
export PATH=$TC/gcc/bin:$PATH
# ccache, if installed (CI caches $CCACHE_DIR between runs)
CC_CMD=$CLANG; command -v ccache >/dev/null && { CC_CMD="ccache $CLANG"; ccache -z >/dev/null; }  # -z: stats for this build only
MK=(make -C "$SRC" -j"$(nproc)" O="$KO" ARCH=arm64 CROSS_COMPILE=aarch64-linux-android-
	CLANG_TRIPLE=aarch64-linux-gnu- CC="$CC_CMD" HOSTCFLAGS=-fcommon)

# EXTRA_FRAGMENTS: optional space-separated config fragments applied after
# ut.fragment (used by the Sailfish OS port for its kernel/sfos.fragment).
log "configure (achilles6_row_wifi_defconfig + kernel/ut.fragment ${EXTRA_FRAGMENTS:-})"
"${MK[@]}" achilles6_row_wifi_defconfig > "$KO/defconfig.log" 2>&1
FRAG=$KO/fragments.cfg
cat "$ROOT/kernel/ut.fragment" ${EXTRA_FRAGMENTS:-} > "$FRAG"
grep -E '^(# )?CONFIG_' "$FRAG" | while read -r line; do
	case "$line" in
	"# CONFIG_"*" is not set") k=${line#\# CONFIG_}; "$SRC/scripts/config" --file "$KO/.config" --disable "${k% is not set}" ;;
	CONFIG_*=y) k=${line%%=*}; "$SRC/scripts/config" --file "$KO/.config" --enable "${k#CONFIG_}" ;;
	CONFIG_*=*) k=${line%%=*}; "$SRC/scripts/config" --file "$KO/.config" --set-val "${k#CONFIG_}" "${line#*=}" ;;
	esac
done
"$SRC/scripts/config" --file "$KO/.config" --set-str LOCALVERSION "$KERNEL_SUFFIX"
"${MK[@]}" olddefconfig > "$KO/olddefconfig.log" 2>&1
missing=$(grep -E '^(# )?CONFIG_' "$FRAG" | while IFS= read -r line; do grep -qxF "$line" "$KO/.config" || echo "  $line"; done)
[ -z "$missing" ] || echo "WARNING: fragment lines not honoured:
$missing" >&2

log "build Image.gz"
"${MK[@]}" Image.gz > "$KO/build.log" 2>&1 || { grep -E ' error: |Error [0-9]|rror:' "$KO/build.log" | head -30; die "kernel build failed (log: $KO/build.log)"; }

log "device tree"
dtc -q -I dtb -O dts -o "$KO/stock-a10.dts" "$ROOT/dtb/stock-a10.dtb"
# DTB_RECOVERY=1: device tree for booting from the `recovery` partition (see make-dtb.py)
python3 "$ROOT/scripts/make-dtb.py" "$KO/stock-a10.dts" "$ROOT/dtb/a9-base.dts" "$KO/tbx606.dts" ${DTB_RECOVERY:+--recovery}
dtc -q -I dts -O dtb -o "$DEST/tbx606.dtb" "$KO/tbx606.dts"

cat "$KO/arch/arm64/boot/Image.gz" "$DEST/tbx606.dtb" > "$DEST/Image.gz-dtb"
cp "$KO/.config" "$DEST/config"
cp "$KO/include/config/kernel.release" "$DEST/kernel.release"
command -v ccache >/dev/null && ccache -s | grep -iE "hits|misses|cache size" | head -4
log "kernel $(cat "$DEST/kernel.release") done"
ls -l "$DEST"
