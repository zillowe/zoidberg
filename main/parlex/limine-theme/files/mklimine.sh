#!/bin/bash
# Draws the wallpaper of the Parlex Limine theme: mklimine.sh <output PNG>
# <wordmark SVG>. The help line is in Zeno Sans UI, which must be installed.
#
# Limine draws its menu as text in the middle of the screen, over a
# wallpaper it does not scale (wallpaper_style: centered): the panel here is
# where the entries land with the font of theme.conf, from 1280x800 up.

set -euo pipefail

out=$1
wordmark=$2
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

rsvg-convert -h 56 -o "$tmp/logo.png" "$wordmark"
# The width, from the PNG's header.
width=$(od -An -tu1 -j16 -N4 "$tmp/logo.png" | awk '{print $1*16777216 + $2*65536 + $3*256 + $4}')
cat >"$tmp/wallpaper.svg" <<EOF
<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="1200" height="760" viewBox="0 0 1200 760">
<rect width="1200" height="760" fill="#232530"/>
<rect x="8.5" y="180.5" width="1183" height="399" rx="16" fill="#282a36" stroke="#33353f"/>
<image x="$(((1200 - width) / 2))" y="76" width="$width" height="56" xlink:href="data:image/png;base64,$(base64 -w0 "$tmp/logo.png")"/>
<text x="600" y="624" text-anchor="middle" font-family="Zeno Sans UI" font-size="20" fill="#7d7f8f">↑ ↓ to choose · Enter to start</text>
</svg>
EOF
rsvg-convert -o "$out" "$tmp/wallpaper.svg"
