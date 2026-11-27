#!/usr/bin/env python3
"""scp-extract.py SCP_PARTITION.img OUTDIR: split an MTK scp partition image into its sub-images.

Each sub-image has a 512-byte header: magic 0x58881688, u32 size, 32-byte name.
Data follows the header and is padded to 16 bytes.
"""
import struct, sys, os
d = open(sys.argv[1], 'rb').read(); out = sys.argv[2]; os.makedirs(out, exist_ok=True)
off = 0; n = 0
while off + 512 <= len(d):
    magic, size = struct.unpack_from('<II', d, off)
    if magic != 0x58881688:
        break
    name = d[off + 8:off + 40].split(b'\0')[0].decode()
    hdr_ext = struct.unpack_from('<IIIIII', d, off + 40)
    data = d[off + 512:off + 512 + size]
    fn = '%02d-%s.bin' % (n, name)
    open(os.path.join(out, fn), 'wb').write(data)
    print('%-28s off=0x%06x size=%7d (0x%x) ext=%s' % (name, off, size, size, ' '.join('%x' % v for v in hdr_ext)))
    off += 512 + ((size + 15) & ~15); n += 1
print('end at 0x%x' % off)
