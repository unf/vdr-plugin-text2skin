#!/bin/sh
# Generates a scrim for t2sAir: black, transparent at the top, eases in to
# 50 per cent alpha over the first EASE rows, then rises linearly to BOTTOM
# per cent at the last row. No dependencies but python3.
#   ./mkscrim.sh [BOTTOM] [HEIGHT] [EASE] [NAME]
#   ./mkscrim.sh                              scrim.png 1920x440 (channel info)
#   ./mkscrim.sh 78 280 110 scrim_replay.png  scrim_replay.png (replay)
set -e
BOTTOM=${1:-78}
HEIGHT=${2:-440}
EASE=${3:-160}
NAME=${4:-scrim.png}
cd "$(dirname "$0")"
python3 - "$BOTTOM" "$HEIGHT" "$EASE" "$NAME" <<'EOF'
import math, struct, sys, zlib
W, MID = 1920, 0.50
bottom = float(sys.argv[1]) / 100.0
H, EASE, name = int(sys.argv[2]), int(sys.argv[3]), sys.argv[4]
rows = []
for y in range(H):
    if y < EASE:
        a = MID * 0.5 * (1 - math.cos(math.pi * y / EASE))
    else:
        a = MID + (bottom - MID) * (y - EASE) / (H - 1 - EASE)
    rows.append(b'\x00' + bytes((0, 0, 0, round(a * 255))) * W)
def chunk(t, d):
    return struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d) & 0xffffffff)
png = b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', W, H, 8, 6, 0, 0, 0)) \
    + chunk(b'IDAT', zlib.compress(b''.join(rows), 9)) + chunk(b'IEND', b'')
open(name, 'wb').write(png)
print('%s %dx%d, bottom alpha %d%%' % (name, W, H, round(bottom * 100)))
EOF
