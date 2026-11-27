#!/bin/bash
# Download the pinned inputs listed in scripts/inputs.lock into $DL and verify
# their sha256. Mirror first (INPUTS_URL), upstream as fallback.
. "$(dirname "$0")/env.sh"
REPO=${GITHUB_REPOSITORY:-stevenrezzonico/ubuntu-touch-lenovo-tb-x606f}
INPUTS_URL=${INPUTS_URL:-https://github.com/$REPO/releases/download/inputs-v1}

ok() { [ -f "$1" ] && echo "$2  $1" | sha256sum -c --status; }

grep -vE '^\s*(#|$)' "$ROOT/scripts/inputs.lock" | while read -r f sum url; do
	dst=$DL/$f
	if ok "$dst" "$sum"; then echo "ok      $f"; continue; fi
	for src in "$INPUTS_URL/$f" "$url"; do
		log "fetch $f from $src"
		curl -fL --retry 3 --retry-delay 5 -o "$dst.part" "$src" || continue
		if ok "$dst.part" "$sum"; then mv "$dst.part" "$dst"; break; fi
		echo "  checksum mismatch, trying next source" >&2
	done
	rm -f "$dst.part"
	ok "$dst" "$sum" || die "could not fetch $f with sha256 $sum"
	echo "fetched $f"
done
