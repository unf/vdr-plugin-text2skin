#!/bin/bash
# Symbols of the skin t2sElchi, drawn at 2x of the skin base (= 4K OSD pixels)
set -e
out=${1:?output dir}
mkdir -p "$out"
FB=/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf
ON='#CCBB22'; OFF='#707070'; REC='#FF3333'

# badge WxH (real px) with text
badge() { # name text color
	magick -size 140x72 xc:none -fill none -stroke "$3" -strokewidth 4 \
		-draw "roundrectangle 3,3 136,68 14,14" \
		-stroke none -fill "$3" -font $FB -pointsize 34 -gravity center \
		-annotate +0+1 "$2" "$out/$1.png"
}
lock() { # name color
	magick -size 140x72 xc:none -fill none -stroke "$2" -strokewidth 4 \
		-draw "roundrectangle 3,3 136,68 14,14" \
		-draw "arc 56,12 84,44 180,360" -draw "line 56,28 56,34" -draw "line 84,28 84,34" \
		-stroke none -fill "$2" -draw "roundrectangle 48,33 92,60 5,5" \
		-fill none -stroke none "$out/$1.png"
}
recbadge() { # name color
	magick -size 140x72 xc:none -fill none -stroke "$2" -strokewidth 4 \
		-draw "roundrectangle 3,3 136,68 14,14" \
		-stroke none -fill "$2" -draw "circle 30,36 30,46" \
		-font $FB -pointsize 30 -gravity center -annotate +14+1 "REC" "$out/$1.png"
}
for v in on off; do
	c=$ON; [ $v = off ] && c=$OFF
	badge vps_$v VPS $c
	badge txt_$v TXT $c
	badge dd_$v DD $c
	lock crypt_$v $c
	r=$REC; [ $v = off ] && r=$OFF
	recbadge rec_$v $r
done

# trick mode symbols 72x72
tri() { # name color points filled(1/0)
	if [ "$4" = 1 ]; then
		magick -size 72x72 xc:none -stroke none -fill "$2" -draw "polygon $3" "$out/$1.png"
	else
		magick -size 72x72 xc:none -stroke "$2" -strokewidth 4 -fill none -draw "polygon $3" "$out/$1.png"
	fi
}
for v in on off; do
	c=$ON; [ $v = off ] && c=$OFF
	tri play_$v  $c "18,10 62,36 18,62" 1
	tri sfwd_$v  $c "18,12 60,36 18,60" 0
	tri srew_$v  $c "54,12 12,36 54,60" 0
	magick -size 72x72 xc:none -stroke none -fill "$c" -draw "polygon 6,12 36,36 6,60" -draw "polygon 36,12 66,36 36,60" "$out/ffwd_$v.png"
	magick -size 72x72 xc:none -stroke none -fill "$c" -draw "polygon 66,12 36,36 66,60" -draw "polygon 36,12 6,36 36,60" "$out/frew_$v.png"
	magick -size 72x72 xc:none -stroke none -fill "$c" -draw "roundrectangle 18,12 30,60 3,3" -draw "roundrectangle 42,12 54,60 3,3" "$out/pause_$v.png"
done

# contact sheet on dark blue for the review
magick montage "$out"/*.png -background '#000066' -geometry +12+12 -tile 10x "$out/../icons_sheet.png"
ls "$out" | wc -l

