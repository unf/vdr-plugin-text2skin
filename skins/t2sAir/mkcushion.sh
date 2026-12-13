#!/bin/sh
# Generates the cushion of the t2sAir menu: a vignette over the whole screen.
# Black, 0 at the edges of the screen, easing in (cosine) to ALPHA per cent over
# EDGEX columns from the left and the right and EDGEY rows from the top and the
# bottom; in the corners both ramps multiply, so there is no edge to be seen, as
# with the scrim of the channel info. The menu draws the plain middle itself as a
# rectangle with the same alpha (clrMenuBg): a rectangle costs nothing on a redraw,
# only the four bands are blended. text2skin keeps the aspect ratio of an image,
# so every image has the size of its box. No dependencies but python3.
#   ./mkcushion.sh [ALPHA] [EDGEX] [EDGEY]
#   ./mkcushion.sh                   60 per cent, 280 columns, 160 rows:
#     cushion-top.png and cushion-bottom.png 1920x160,
#     cushion-left.png and cushion-right.png 280x760
set -e
ALPHA=${1:-60}
EDGEX=${2:-280}
EDGEY=${3:-160}
cd "$(dirname "$0")"
python3 - "$ALPHA" "$EDGEX" "$EDGEY" <<'EOF'
import math, struct, sys, zlib
SW, SH = 1920, 1080
alpha = float(sys.argv[1]) / 100.0
EX, EY = int(sys.argv[2]), int(sys.argv[3])
def ramp(d, e):
    # d: pixel index from the edge of the screen; 0 at the edge, 1 from e on
    t = (d + 0.5) / e
    return 1.0 if t >= 1 else 0.5 * (1 - math.cos(math.pi * t))
rx = [ramp(min(x, SW - 1 - x), EX) for x in range(SW)]
ry = [ramp(min(y, SH - 1 - y), EY) for y in range(SH)]
def chunk(t, d):
    return struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d) & 0xffffffff)
def png(name, x0, x1, y0, y1):
    raw = b''.join(b'\x00' + b''.join(bytes((0, 0, 0, round(alpha * rx[x] * ry[y] * 255))) for x in range(x0, x1))
                   for y in range(y0, y1))
    open(name, 'wb').write(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', x1 - x0, y1 - y0, 8, 6, 0, 0, 0))
        + chunk(b'IDAT', zlib.compress(raw, 9)) + chunk(b'IEND', b''))
png('cushion-top.png', 0, SW, 0, EY)
png('cushion-bottom.png', 0, SW, SH - EY, SH)
png('cushion-left.png', 0, EX, EY, SH - EY)
png('cushion-right.png', SW - EX, SW, EY, SH - EY)
print('cushion-*.png: alpha %d%% (clrMenuBg %02X000000), edges %d columns, %d rows; middle x %d..%d, y %d..%d'
      % (round(alpha * 100), round(alpha * 255), EX, EY, EX, SW - 1 - EX, EY, SH - 1 - EY))
EOF
