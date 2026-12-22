#!/bin/bash
# dracut module 90parlex-plymouth (@main/parlex-plymouth-theme): Plymouth's
# text in the initramfs (the passphrase prompt, messages, the console log)
# in Zeno, Parlex's typeface. In the initramfs Plymouth draws text with its
# label-freetype plug-in, which reads only /usr/share/fonts/Plymouth.ttf
# and Plymouth-monospace.ttf: plymouth-populate-initrd (dracut's plymouth
# module, which runs first) links them to fontconfig's default fonts, and
# this module points them at Zeno Sans UI and Zeno Mono Text instead.

check() {
	return 0
}

depends() {
	return 0
}

# parlex_font_link <name in /usr/share/fonts> <font>: points Plymouth's
# font <name> at <font>, where the plymouth module put it in.
parlex_font_link() {
	local name=$initdir/usr/share/fonts/$1 font=$2
	[[ -L $name || -e $name ]] || return 0
	[[ -f ${dracutsysrootdir-}$font ]] || return 0
	inst_simple "$font"
	ln -sfn "$font" "$name"
}

install() {
	parlex_font_link Plymouth.ttf /usr/share/fonts/TTF/ZenoSansUI.ttf
	parlex_font_link Plymouth-monospace.ttf /usr/share/fonts/TTF/ZenoMonoText.ttf
}
