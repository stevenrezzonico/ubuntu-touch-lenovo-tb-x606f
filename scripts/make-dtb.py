#!/usr/bin/env python3
"""Device tree for the Ubuntu Touch kernel: the stock Android 10 DTB with the
gce node's `mboxes` taken from the Android 9 device tree.

The A10 tree routes CMDQ threads 8-10 through the secure mailbox
(gce_mbox_svp), which the A9 kernel cannot serve ("mbox client not ready for
thread:8"): camera post-processing (MDP) fails, green preview, crash on capture.

--recovery additionally reserves the SCP block at 0x9f900000. Only for booting
from the `recovery` partition, where LK leaves the sensor hub off and the kernel
loads it (kernel patch 0001). In a normal boot LK reserves that block itself and
halts in reserved_memory_conflict_check if the DT declares it too.

usage: make-dtb.py A10.dts A9.dts OUT.dts [--recovery]
"""
import re
import sys

a10_path, a9_path, out_path = sys.argv[1:4]
recovery = '--recovery' in sys.argv[4:]
s = open(a10_path).read()
a9 = open(a9_path).read()

if recovery:
    anchor = '\t\treserve-memory-scp_share {'
    assert s.count(anchor) == 1 and 'tbx606-scp-lk' not in s
    node = ('\t\ttbx606-scp-lk@9f900000 {\n'
            '\t\t\tcompatible = "tbx606,scp-lk-reserved";\n'
            '\t\t\treg = <0x00 0x9f900000 0x00 0x600000>;\n'
            '\t\t\tno-map;\n'
            '\t\t};\n\n')
    s = s.replace(anchor, node + anchor)


def gce_mboxes(text):
    i = text.index('\tgce@10238000 {')
    m = re.compile(r'^\t\tmboxes = <[^>]*>;$', re.M).search(text, i)
    assert m and m.start() - i < 20000
    return m


ma, m9 = gce_mboxes(s), gce_mboxes(a9)
# both trees must name the normal mailbox by the same phandle
pa = re.search(r'mediatek,mailbox-gce = <(0x[0-9a-f]+)>', s).group(1)
p9 = re.search(r'mediatek,mailbox-gce = <(0x[0-9a-f]+)>', a9).group(1)
assert pa == p9, (pa, p9)
s = s[:ma.start()] + m9.group(0) + s[ma.end():]
open(out_path, 'w').write(s)
print('dtb: gce', m9.group(0).strip()[:60], '...', '(recovery)' if recovery else '(normal boot)')
