#!/bin/bash
# Makes the Parlex GRUB theme: mkgrubtheme.sh <output dir> <wordmark SVG>
# <font>, the font being Zeno Sans UI (its regular instance). Every image is drawn here as SVG and rendered with
# rsvg-convert; the fonts are made with grub-mkfont ($GRUB_MKFONT, by
# default grub-mkfont).
#
# The look: a #232530 screen, the Parlex wordmark at the top, the menu on a
# #282a36 panel with rounded corners and a faint border, the selected entry
# on a rounded #5754f3 bar in white (the others #c0c0c0), the keys' help in
# #adadad at the bottom and the countdown under it in #7d7f8f.
#
# GRUB draws the theme at the screen's resolution without scaling it, so
# there is one theme file per size, sharing nothing but the fonts:
#   theme.txt        screens about 1920x1080
#   theme-1440p.txt  2560x1440 and larger
#   theme-720p.txt   1280x800, 1366x768 and smaller (the design's own size)
# Rounded shapes are nine-slice boxes (GRUB's *_nw.png ... *_se.png): the
# corners keep their size and the edges and centre stretch.

set -euo pipefail

out=$1
wordmark=$2
ttf=$3
mkfont=${GRUB_MKFONT:-grub-mkfont}

desktop="#232530"
panel="#282a36"
border="#ffffff"
border_opacity="0.06"
accent="#5754f3"
thumb="#4a4c5e"

mkdir -p "$out"

# render <name> <width> <height> <viewBox> <body>: one PNG from SVG markup.
render() {
	printf '<svg xmlns="http://www.w3.org/2000/svg" width="%s" height="%s" viewBox="%s">%s</svg>\n' \
		"$2" "$3" "$4" "$5" >"$out/.tmp.svg"
	rsvg-convert -w "$2" -h "$3" -o "$out/$1" "$out/.tmp.svg"
	rm -f "$out/.tmp.svg"
}

# box <prefix> <radius> <body>: the nine slices of a (2r+1)-pixel square
# drawn by <body>: r x r corners, one-pixel edges and a one-pixel centre.
box() {
	local p=$1 r=$2 body=$3 a b
	a=$r
	b=$((r + 1))
	render "${p}_nw.png" "$r" "$r" "0 0 $r $r" "$body"
	render "${p}_n.png" 1 "$r" "$a 0 1 $r" "$body"
	render "${p}_ne.png" "$r" "$r" "$b 0 $r $r" "$body"
	render "${p}_w.png" "$r" 1 "0 $a $r 1" "$body"
	render "${p}_c.png" 1 1 "$a $a 1 1" "$body"
	render "${p}_e.png" "$r" 1 "$b $a $r 1" "$body"
	render "${p}_sw.png" "$r" "$r" "0 $b $r $r" "$body"
	render "${p}_s.png" 1 "$r" "$a $b 1 $r" "$body"
	render "${p}_se.png" "$r" "$r" "$b $b $r $r" "$body"
}

# rounded <radius> <fill> [<stroke> <stroke opacity>]: a rounded square of
# side 2r+1, its border (when given) one pixel wide on the inside edge.
rounded() {
	local r=$1 s=$(($1 * 2 + 1))
	if [ $# -gt 2 ]; then
		printf '<rect x="0.5" y="0.5" width="%s" height="%s" rx="%s" fill="%s" stroke="%s" stroke-opacity="%s"/>' \
			"$((s - 1))" "$((s - 1))" "$(($1))" "$2" "$3" "$4"
	else
		printf '<rect width="%s" height="%s" rx="%s" fill="%s"/>' "$s" "$s" "$r" "$2"
	fi
}

# The PNG's width, from its header.
png_width() {
	od -An -tu1 -j16 -N4 "$1" | awk '{print $1*16777216 + $2*65536 + $3*256 + $4}'
}

# The fonts, at each size a theme uses. grub-mkfont names them
# "<family> <style> <size>" (Zeno Sans UI Regular 24).
for size in 14 18 24 32; do
	"$mkfont" -s "$size" -o "$out/zeno-sans-ui-$size.pf2" "$ttf"
done

# variant <theme file> <tag> <menu font> <help font> <logo height>
#   <menu width> <panel radius> <bar radius> <row height> <row gap>
#   <text inset> <scrollbar width> <help bottom>
# All sizes in pixels, scaled from the design (1280x800: 18, 14, 42, 620,
# 12, 8, 44, 4, 18, 6, 70).
variant() {
	local file=$1 tag=$2 font=$3 help=$4 logo_h=$5 width=$6 radius=$7
	local bar=$8 row=$9 gap=${10} inset=${11} sw=${12} bottom=${13}
	local rows=5 item_h spacing height line logo_w

	box "menu-$tag" "$radius" "$(rounded "$radius" "$panel" "$border" "$border_opacity")"
	box "select-$tag" "$bar" "$(rounded "$bar" "$accent")"
	# The other entries get an empty box of the same size, so their text
	# lines up with the selected entry's.
	box "item-$tag" "$bar" ""
	box "thumb-$tag" "$((sw / 2))" "$(rounded "$((sw / 2))" "$thumb")"
	render "frame-${tag}_c.png" 1 1 "0 0 1 1" ""
	rsvg-convert -h "$logo_h" -o "$out/logo-$tag.png" "$wordmark"
	logo_w=$(png_width "$out/logo-$tag.png")

	# A row is its text area (item_height) with the bar's rounded ends
	# above and below it; rows are a gap apart.
	item_h=$((row - 2 * bar))
	spacing=$((gap + 2 * bar))
	height=$((2 * radius + rows * (row + gap) - gap))
	line=$((help * 3 / 2))

	cat >"$out/$file" <<-EOF
		# The Parlex GRUB theme ($tag), made by mkgrubtheme.sh.
		title-text: ""
		desktop-color: "$desktop"
		message-font: "Zeno Sans UI Regular $help"
		message-color: "#adadad"
		message-bg-color: "$desktop"
		terminal-font: "Unifont Regular 16"

		+ image {
			left = 50%-$((logo_w / 2))
			top = 15%
			width = $logo_w
			height = $logo_h
			file = "logo-$tag.png"
		}

		+ boot_menu {
			left = 50%-$((width / 2))
			top = 30%
			width = $width
			height = $height
			menu_pixmap_style = "menu-${tag}_*.png"
			item_pixmap_style = "item-${tag}_*.png"
			selected_item_pixmap_style = "select-${tag}_*.png"
			item_font = "Zeno Sans UI Regular $font"
			selected_item_font = "Zeno Sans UI Regular $font"
			item_color = "#c0c0c0"
			selected_item_color = "#ffffff"
			item_height = $item_h
			item_spacing = $spacing
			item_padding = 0
			icon_width = 0
			icon_height = 0
			item_icon_space = $((inset - bar))
			scrollbar = true
			scrollbar_frame = "frame-${tag}_*.png"
			scrollbar_thumb = "thumb-${tag}_*.png"
			scrollbar_width = $sw
			scrollbar_left_pad = $((gap * 2))
			scrollbar_right_pad = 0
			scrollbar_top_pad = $bar
			scrollbar_bottom_pad = $bar
		}

		+ label {
			left = 0
			top = 100%-$((bottom + 2 * line))
			width = 100%
			height = $line
			align = "center"
			font = "Zeno Sans UI Regular $help"
			color = "#adadad"
			text = "↑ ↓ to choose · Enter to start · e to edit the entry · c for a command line"
		}

		+ label {
			id = "__timeout__"
			left = 0
			top = 100%-$((bottom + line))
			width = 100%
			height = $line
			align = "center"
			font = "Zeno Sans UI Regular $help"
			color = "#7d7f8f"
			text = "The selected entry starts in %d s"
		}
	EOF
}

variant theme.txt 1080p 24 18 56 840 16 11 60 6 24 8 94
variant theme-1440p.txt 1440p 32 24 76 1120 22 14 80 8 32 10 126
variant theme-720p.txt 720p 18 14 42 620 12 8 44 4 18 6 70
