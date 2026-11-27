#!/usr/bin/env python3
"""rawcrop.py IN.raw OUT.png X Y W H : crop a 1200x1920 RGBA dump at full resolution."""
import sys, zlib, struct
src, dst, x, y, w, h = sys.argv[1], sys.argv[2], *map(int, sys.argv[3:7])
d = open(src, 'rb').read(); W = 1200
rows = []
for r in range(y, y + h):
    row = d[(r * W + x) * 4:(r * W + x + w) * 4]
    rows.append(b'\0' + b''.join(row[i:i + 3] for i in range(0, len(row), 4)))
def chunk(t, b): return struct.pack('>I', len(b)) + t + b + struct.pack('>I', zlib.crc32(t + b))
open(dst, 'wb').write(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, 2, 0, 0, 0))
    + chunk(b'IDAT', zlib.compress(b''.join(rows), 6)) + chunk(b'IEND', b''))
