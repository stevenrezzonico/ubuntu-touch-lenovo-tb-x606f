#!/usr/bin/env python3
"""raw2png.py IN.raw OUT.png [W H] [scale]: mirscreencast RGBA dump -> PNG (downscaled)."""
import sys, zlib, struct
src, dst = sys.argv[1], sys.argv[2]
w = int(sys.argv[3]) if len(sys.argv) > 3 else 1200
h = int(sys.argv[4]) if len(sys.argv) > 4 else 1920
s = int(sys.argv[5]) if len(sys.argv) > 5 else 3
d = open(src, 'rb').read()
rows = []
for y in range(0, h - h % s, s):
    row = d[y * w * 4:(y + 1) * w * 4]
    px = bytearray()
    for x in range(0, w - w % s, s):
        px += row[x * 4:x * 4 + 3]
    rows.append(b'\0' + bytes(px))
def chunk(t, b): return struct.pack('>I', len(b)) + t + b + struct.pack('>I', zlib.crc32(t + b))
png = b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', w // s, len(rows), 8, 2, 0, 0, 0)) \
    + chunk(b'IDAT', zlib.compress(b''.join(rows), 6)) + chunk(b'IEND', b'')
open(dst, 'wb').write(png)
