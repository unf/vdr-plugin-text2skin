#!/bin/bash
# Symbols of the skin t2sAir, drawn at 2x of the skin base (= 4K OSD pixels).
# White on transparent with a dark outline (1 unit, 75 per cent) and a shadow
# (2 units right and down, 70 per cent), like the text of the skin. The skin
# colours them with the attribute tint: white takes the tint colour, the dark
# outline and shadow stay dark.
#   ./mkicons.sh [OUTDIR]   (default: the directory of this script)
set -e
out=${1:-$(dirname "$0")}
mkdir -p "$out"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
FB=/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf

# finish NAME: $tmp/NAME.png (white glyph) -> $out/NAME.png with outline and shadow
finish() {
	magick "$tmp/$1.png" -alpha extract -morphology Dilate Disk:2 "$tmp/$1_m.png"
	magick "$tmp/$1_m.png" -background black -alpha shape -channel A -evaluate multiply 0.75 +channel "$tmp/$1_o.png"
	magick "$tmp/$1_m.png" -background black -alpha shape -channel A -evaluate multiply 0.70 +channel \
		-roll +4+4 "$tmp/$1_s.png"
	magick "$tmp/$1_s.png" "$tmp/$1_o.png" -composite "$tmp/$1.png" -composite "$out/$1.png"
}

# badges: canvas 100x56 (50x28 units), frame 4..91 x 4..47, stroke 3.
# Outline and shadow only around the frame: inside, text and signs stay
# plain white, an outline there makes small letters look blurred. The text
# gets a thin stroke of its own colour, a little stronger than regular.
frame() { # name
	magick -size 100x56 xc:none -fill none -stroke white -strokewidth 3 \
		-draw "roundrectangle 4,4 91,47 9,9" "$tmp/$1.png"
	cp "$tmp/$1.png" "$tmp/$1_f.png"
}
# finish_badge NAME: outline and shadow from the frame, then frame plus inside
finish_badge() {
	magick "$tmp/$1_f.png" -alpha extract -morphology Dilate Disk:2 "$tmp/$1_m.png"
	magick "$tmp/$1_m.png" -background black -alpha shape -channel A -evaluate multiply 0.75 +channel "$tmp/$1_o.png"
	magick "$tmp/$1_m.png" -background black -alpha shape -channel A -evaluate multiply 0.70 +channel \
		-roll +4+4 "$tmp/$1_s.png"
	magick "$tmp/$1_s.png" "$tmp/$1_o.png" -composite "$tmp/$1.png" -composite "$out/$1.png"
}
badge() { # name text
	frame "$1"
	magick "$tmp/$1.png" \( -size 88x44 xc:none -fill white -stroke white -strokewidth 0.8 \
		-font $FB -pointsize 20 -gravity center -annotate +0+1 "$2" \) \
		-gravity northwest -geometry +4+4 -composite "$tmp/$1.png"
	finish_badge "$1"
}
badge vps VPS
badge txt TXT
badge dd DD
frame crypt
magick "$tmp/crypt.png" -fill none -stroke white -strokewidth 2.5 \
	-draw "arc 42,13 54,27 180,360" -draw "line 42,20 42,24" -draw "line 54,20 54,24" \
	-stroke none -fill white -draw "roundrectangle 39,23 57,37 3,3" "$tmp/crypt.png"
finish_badge crypt
frame rec
magick "$tmp/rec.png" -fill white -draw "circle 20,26 20,31" \
	\( -size 64x44 xc:none -fill white -stroke white -strokewidth 0.8 \
	-font $FB -pointsize 18 -gravity center -annotate +0+1 "REC" \) \
	-gravity northwest -geometry +27+4 -composite "$tmp/rec.png"
finish_badge rec

# trick modes: canvas 80x80 (40x40 units), symbol in 4..75
magick -size 80x80 xc:none -fill white -draw "polygon 22,14 66,40 22,66" "$tmp/play.png"
magick -size 80x80 xc:none -fill none -stroke white -strokewidth 4 -draw "polygon 22,16 64,40 22,64" "$tmp/sfwd.png"
magick -size 80x80 xc:none -fill none -stroke white -strokewidth 4 -draw "polygon 58,16 16,40 58,64" "$tmp/srew.png"
magick -size 80x80 xc:none -fill white -draw "polygon 10,16 40,40 10,64" -draw "polygon 40,16 70,40 40,64" "$tmp/ffwd.png"
magick -size 80x80 xc:none -fill white -draw "polygon 70,16 40,40 70,64" -draw "polygon 40,16 10,40 40,64" "$tmp/frew.png"
magick -size 80x80 xc:none -fill white -draw "roundrectangle 22,16 34,64 3,3" -draw "roundrectangle 46,16 58,64 3,3" "$tmp/pause.png"
for s in play sfwd srew ffwd frew pause; do finish $s; done

# volume: canvas 80x80 (40x40 units), a speaker with two waves; mute: the speaker with a cross
magick -size 80x80 xc:none -fill white -draw "polygon 8,30 20,30 38,14 38,66 20,50 8,50" \
	-fill none -stroke white -strokewidth 4 -draw "arc 32,28 56,52 -50,50" -draw "arc 22,16 70,64 -50,50" "$tmp/volume.png"
magick -size 80x80 xc:none -fill white -draw "polygon 8,30 20,30 38,14 38,66 20,50 8,50" \
	-fill none -stroke white -strokewidth 4 -draw "line 50,30 70,50" -draw "line 70,30 50,50" "$tmp/mute.png"
for s in volume mute; do finish $s; done

ls "$out"/*.png | wc -l
