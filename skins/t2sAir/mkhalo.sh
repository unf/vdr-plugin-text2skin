#!/bin/sh
# Generates halo.png for t2sAir: the soft dark spot behind the mode symbol when
# it stands alone on the picture (replaySmall). Two parts, both black:
# - a dense dot, hardly larger than the symbol: ALPHA per cent out to CORE
#   units from its centre, then falling fast (half the alpha HALF units on);
#   ALPHA is what the replay info (scrim_replay.png) has behind the symbol,
#   about 54 per cent; a little less, so the dot stays light, the replay info
#   darkens a touch when it comes up
# - under it a pale wide ground of BASE per cent; both ease out to 0 over EASE
#   units (cosine, as the menu cushion): no edge to be seen.
# The image covers the box of replaySmall, x 0..259, y 755..1079 of the skin
# base; the centre of the symbol (x 60..99, y 913..952) is at 80/178 of it.
# Drawn at 2x of the skin base (= 4K OSD pixels): text2skin keeps the aspect
# ratio of an image, so it has the size of its box. Left and bottom it ends at
# the screen edge. No dependencies but python3.
#   ./mkhalo.sh [ALPHA] [CORE] [HALF] [BASE] [EASE]   (default 48 16 9 10 150)
set -e
ALPHA=${1:-48}
CORE=${2:-16}
HALF=${3:-9}
BASE=${4:-10}
EASE=${5:-150}
cd "$(dirname "$0")"
python3 - "$ALPHA" "$CORE" "$HALF" "$BASE" "$EASE" <<'EOF'
import math, struct, sys, zlib
A, C, H, B, E = float(sys.argv[1]) / 100.0, float(sys.argv[2]), float(sys.argv[3]), float(sys.argv[4]) / 100.0, float(sys.argv[5])
S = 2                      # OSD pixels per skin unit
W, HB = 260, 325           # box in skin units
CX, CY = 80.0, 178.0       # centre of the symbol in the box
def alpha(r):
    d = max(0.0, r - C)
    if d >= E:
        return 0.0
    ease = 0.5 * (1 + math.cos(math.pi * d / E))
    dot = (A - B) / (1 + (d / H) ** 2)
    return (dot + B) * ease
rows = []
for py in range(HB * S):
    row = bytearray(b'\x00')
    for px in range(W * S):
        a = alpha(math.hypot((px + 0.5) / S - CX, (py + 0.5) / S - CY))
        row += bytes((0, 0, 0, round(a * 255)))
    rows.append(bytes(row))
def chunk(t, d):
    return struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d) & 0xffffffff)
png = b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', W * S, HB * S, 8, 6, 0, 0, 0)) \
    + chunk(b'IDAT', zlib.compress(b''.join(rows), 9)) + chunk(b'IEND', b'')
open('halo.png', 'wb').write(png)
print('halo.png %dx%d: %d%% to %d units, half at +%d, ground %d%%, eases out over %d'
      % (W * S, HB * S, round(A * 100), C, H, round(B * 100), E))
print('profile from the centre, every 10 units:', [round(alpha(r) * 100) for r in range(0, 180, 10)])
EOF
