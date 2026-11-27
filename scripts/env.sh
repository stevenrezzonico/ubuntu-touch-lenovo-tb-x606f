# Common settings for the build scripts (sourced, not run).
#   ROOT  repository root
#   WORK  build directory (default: $ROOT/build), override for a bigger disk
#   DL    downloaded inputs, verified against scripts/inputs.lock
#   OUT   final images
set -euo pipefail
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
WORK=${WORK:-$ROOT/build}
DL=${DL:-$WORK/dl}
OUT=${OUT:-$WORK/out}
mkdir -p "$WORK" "$DL" "$OUT"

# Kernel version suffix (shows up in `uname -r`)
KERNEL_SUFFIX=${KERNEL_SUFFIX:--ut}
unset LOCALVERSION  # make would append it a second time

log() { printf '\033[1m==> %s\033[0m\n' "$*" >&2; }
die() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }

# path of a verified input from inputs.lock
input() {
	local f=$DL/$1
	[ -f "$f" ] || die "input $1 missing, run scripts/fetch-inputs.sh"
	echo "$f"
}
