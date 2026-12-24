#!/bin/bash
# Makes the Parlex Plymouth theme's images: mkplymouththeme.sh <output dir>
# <logo SVG> <dark wordmark SVG>. Every image is drawn here as SVG and
# rendered with rsvg-convert.
#
# The images two-step reads from the theme's directory:
#   throbber-0001..0030.png  the spinner while booting (one turn a second:
#                            two-step plays 30 frames a second)
#   animation-0001..0012.png the spinner fading out (the end animation; a
#                            theme without one has its throbber taken for
#                            it, and then shows no spinner)
#   watermark.png            the Parlex wordmark, at the bottom
#   bgrt-fallback.png        the Parlex logo, where the firmware has no
#                            logo (BGRT) to show
#   entry.png, bullet.png    the passphrase field (#1f212a, rounded, with
#                            a #5754f3 border and glow) and its dots
#   lock.png                 a lock (#adadad) left of the field

set -euo pipefail

out=$1
logo=$2
wordmark=$3

mkdir -p "$out"

# render <name> <width> <height> <body>: one PNG from SVG markup.
render() {
	printf '<svg xmlns="http://www.w3.org/2000/svg" width="%s" height="%s" viewBox="0 0 %s %s">%s</svg>\n' \
		"$2" "$3" "$2" "$3" "$4" >"$out/.tmp.svg"
	rsvg-convert -w "$2" -h "$3" -o "$out/$1" "$out/.tmp.svg"
	rm -f "$out/.tmp.svg"
}

# spinner <angle> <opacity>: a 32-pixel ring (a faint track and a quarter
# arc) turned by <angle> degrees.
spinner() {
	printf '<g opacity="%s" transform="rotate(%s 16 16)">' "$2" "$1"
	printf '<circle cx="16" cy="16" r="13.5" fill="none" stroke="#ffffff" stroke-opacity="0.15" stroke-width="3"/>'
	# The arc: a quarter of the circle (2*pi*13.5/4), from the top.
	printf '<circle cx="16" cy="16" r="13.5" fill="none" stroke="#e0e0e0" stroke-width="3" stroke-dasharray="21.2 63.6" transform="rotate(-135 16 16)"/>'
	printf '</g>'
}

for i in $(seq 1 30); do
	render "$(printf 'throbber-%04d.png' "$i")" 32 32 "$(spinner $(((i - 1) * 12)) 1)"
done
for i in $(seq 1 12); do
	render "$(printf 'animation-%04d.png' "$i")" 32 32 \
		"$(spinner $(((i - 1) * 12)) "$(awk -v i="$i" 'BEGIN { printf "%.3f", (12 - i) / 11 }')")"
done

rsvg-convert -h 32 -o "$out/watermark.png" "$wordmark"
rsvg-convert -h 128 -o "$out/bgrt-fallback.png" "$logo"

# The field: 360x40 with an 8-pixel radius, inside a 3-pixel glow.
render entry.png 366 46 \
	'<rect x="0" y="0" width="366" height="46" rx="11" fill="#5754f3" fill-opacity="0.25"/><rect x="3.5" y="3.5" width="359" height="39" rx="8" fill="#1f212a" stroke="#5754f3"/>'
# A dot per character, 14 pixels apart.
render bullet.png 14 14 '<circle cx="7" cy="7" r="3" fill="#ffffff"/>'
# A padlock outline, 18 pixels, 10 pixels from the field.
render lock.png 28 18 \
	'<g transform="scale(0.75)" fill="none" stroke="#adadad" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect x="4" y="11" width="16" height="10" rx="2"/><path d="M8 11V7.5a4 4 0 0 1 8 0V11"/></g>'
