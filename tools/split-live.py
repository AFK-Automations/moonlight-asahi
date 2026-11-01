#!/usr/bin/env python3
"""Split a pktdump HEVC capture at each VPS and keep only groups whose SPS size matches WxH.
Usage: split-live.py in.bin out.h265 1920x1080"""
import re, subprocess, sys, tempfile, os
data = open(sys.argv[1], 'rb').read()
want = sys.argv[3]
# HEVC VPS NAL: start code then nal_unit_type 32 -> first byte 0x40
starts = [m.start() for m in re.finditer(b'\x00\x00\x00\x01\x40\x01|\x00\x00\x01\x40\x01', data)]
starts.append(len(data))
out = bytearray(); kept = 0
for a, b in zip(starts, starts[1:]):
    seg = data[a:b]
    with tempfile.NamedTemporaryFile(suffix='.h265', delete=False) as t:
        t.write(seg); p = t.name
    r = subprocess.run(['/usr/bin/ffprobe', '-v', 'error', '-select_streams', 'v:0', '-show_entries',
                        'stream=width,height', '-of', 'csv=p=0:s=x', p], capture_output=True, text=True)
    os.unlink(p)
    if r.stdout.strip() == want:
        out += seg; kept += 1
open(sys.argv[2], 'wb').write(out)
print(f"groups total={len(starts)-1} kept={kept} bytes={len(out)}")
