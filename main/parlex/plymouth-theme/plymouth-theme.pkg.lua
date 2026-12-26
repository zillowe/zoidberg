local version = ZOI.VERSION or "2026.12"
local once = REQUIRE("once")
local sh = REQUIRE("sh")

-- Parlex Linux's boot splash: a two-step theme like Fedora's bgrt (the
-- firmware's own logo, from the ACPI BGRT table, stays on screen), with a
-- spinner below it, the Parlex wordmark at the bottom and a black
-- background. Where the firmware has no logo (virtual machines, BIOS) the
-- Parlex logo takes its place. The passphrase prompt is a dark rounded
-- field with a #5754f3 border, a lock left of it, and two-step's prompt
-- text below it. Unlike bgrt, the prompt keeps the firmware's logo on
-- screen (it is drawn below it).
--
-- The images are drawn at build time (files/mkplymouththeme.sh, SVG
-- rendered with rsvg-convert) from the logos @core/filesystem installs;
-- the keyboard layout and Caps Lock indicators are the spinner theme's
-- (@main/plymouth renders them), linked from there. Text is in Zeno,
-- Parlex's typeface (@main/fonts/zeno): the theme names Zeno Sans UI for
-- Plymouth's Pango labels, and in the initramfs, where Plymouth only reads
-- /usr/share/fonts/Plymouth.ttf (fontconfig's default font, linked there by
-- plymouth-populate-initrd), a dracut module (files/module-setup.sh, run
-- after dracut's plymouth module) links Zeno there instead.
--
-- Installing it makes it the default theme (with plymouth-set-default-theme,
-- in /etc/plymouth/plymouthd.conf) while the default is still
-- @main/plymouth's bgrt; removing it puts bgrt back. The initramfs images
-- are built again by @core/dracut's transaction hook after an install or
-- upgrade (it runs when a package installs files under /usr/lib/dracut, as
-- this one's module), and by this package's hook after its removal.
-- Plymouth draws a splash only when the kernel command line has `splash`
-- (or `rhgb`); otherwise it shows the boot messages.

metadata({
	name = "plymouth-theme",
	repo = "main/parlex",
	version = version,
	revision = "1",
	description = "Parlex Linux boot splash theme for Plymouth",
	website = "https://zillowe.qzz.io/docs/parlex/linux",
	license = "0BSD",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	replaces = { "@main/parlex-plymouth-theme<=2026.12" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "boot", "splash", "theme", "parlex" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- The Parlex logos.
					"zoi:@core/filesystem",
					-- rsvg-convert.
					"zoi:@main/librsvg",
				},
			},
		},
	},
	-- test() checks the spinner theme's indicators the links point to.
	test = {
		required = {
			"zoi:@main/plymouth",
		},
	},
	runtime = {
		required = {
			"zoi:@main/fonts/zeno",
			"zoi:@main/plymouth",
		},
	},
})

local theme_dir = "/usr/share/plymouth/themes/parlex"

-- Builds each kernel's initramfs again (where it has one) after a removal,
-- as @core/dracut's transaction hook does after an install: for this
-- machine on a booted system, for any machine in an image or an
-- installation target. A failure is reported but not fatal: the splash
-- then changes with the next initramfs.
local rebuild_initramfs = [[
if command -v dracut >/dev/null 2>&1; then
	hostonly=""
	if [ ! -d /run/systemd/system ]; then
		hostonly="--no-hostonly"
	fi
	for mod_pkg in /usr/lib/modules/*/pkgbase; do
		[ -f "$mod_pkg" ] || continue
		pkgbase=$(cat "$mod_pkg")
		kver=$(basename "$(dirname "$mod_pkg")")
		[ -f "/boot/initramfs-${pkgbase}.img" ] || continue
		echo "--> Building initramfs for ${pkgbase} (${kver}) with the new boot splash"
		dracut --force -L 3 $hostonly "/boot/initramfs-${pkgbase}.img" --kver "$kver" ||
			echo "dracut failed for ${pkgbase} (${kver}): the boot splash changes with the next initramfs" >&2
	done
fi
]]

-- The default theme becomes parlex while it is still @main/plymouth's
-- default (bgrt): an administrator's choice is kept. @core/dracut's hook
-- then builds the initramfs images with it.
local make_default = [[
# Replacing @main/parlex-plymouth-theme (the old name, removed only afterwards)
# is an update: the user's choice stays.
for d in /var/lib/zoi/pkgs/store/*-parlex-plymouth-theme; do
	[ ! -d "$d" ] || exit 0
done
if [ -f ]] .. theme_dir .. [[/parlex.plymouth ] && command -v plymouth-set-default-theme >/dev/null 2>&1 &&
	[ "$(plymouth-set-default-theme)" = bgrt ]; then
	plymouth-set-default-theme parlex
fi
]]

-- Once the theme is gone, the default goes back to @main/plymouth's.
local reset_default = [[
if [ ! -e ]] .. theme_dir .. [[/parlex.plymouth ] && command -v plymouth-set-default-theme >/dev/null 2>&1 &&
	[ "$(plymouth-set-default-theme)" = parlex ]; then
	plymouth-set-default-theme --reset
]] .. rebuild_initramfs .. [[
fi
]]

hooks({
	post_install = { make_default },
	post_remove = { reset_default },
})

function prepare()
	-- The theme is made from the recipe's files and @core/filesystem's logos.
end

function build()
	once.run("built", function()
		sh.run([[
			bash "$PKGLUADIR/files/mkplymouththeme.sh" parlex \
				/usr/share/pixmaps/parlex-logo.svg \
				/usr/share/pixmaps/parlex-logo-text-dark.svg
		]])
	end)
end

function package()
	sh.run(
		[[
		d="$ROOT$THEME"
		install -d "$d"
		install -m644 parlex/*.png "$d/"
		install -m644 "$PKGLUADIR/files/parlex.plymouth" "$d/parlex.plymouth"
		# The keyboard layout and Caps Lock indicators: the spinner theme's.
		for f in keyboard.png keymap-render.png capslock.png; do
			ln -s "../spinner/$f" "$d/$f"
		done
		install -Dm755 "$PKGLUADIR/files/module-setup.sh" \
			"$ROOT/usr/lib/dracut/modules.d/90parlex-plymouth/module-setup.sh"
	]],
		{ THEME = theme_dir }
	)
	-- The theme and its images are written for this package.
	zlicense("${pkgluadir}/files/LICENSE.0BSD", "LICENSE")
end

function test()
	sh.run(
		[[
		d="$ROOT$THEME"
		grep -qx 'ModuleName=two-step' "$d/parlex.plymouth"
		grep -qx "ImageDir=$THEME" "$d/parlex.plymouth"
		grep -qx 'UseFirmwareBackground=true' "$d/parlex.plymouth"
		grep -qx 'Font=Zeno Sans UI 12' "$d/parlex.plymouth"
		m="$ROOT/usr/lib/dracut/modules.d/90parlex-plymouth/module-setup.sh"
		test -x "$m"
		bash -n "$m"
		grep -q 'ZenoSansUI.ttf' "$m"
		test "$(ls "$d"/throbber-*.png | wc -l)" = 30
		test "$(ls "$d"/animation-*.png | wc -l)" = 12
		for f in watermark bgrt-fallback entry bullet lock throbber-0001 animation-0012; do
			test "$(head -c 8 "$d/$f.png" | od -An -tx1 | tr -d ' \n')" = 89504e470d0a1a0a
		done
		# Sizes two-step lays the prompt out with.
		test "$(od -An -tu1 -j16 -N8 "$d/entry.png" | tr -s ' ')" = " 0 0 1 110 0 0 0 46"
		test "$(od -An -tu1 -j16 -N8 "$d/throbber-0001.png" | tr -s ' ')" = " 0 0 0 32 0 0 0 32"
		test "$(readlink "$d/keymap-render.png")" = ../spinner/keymap-render.png
		test -e /usr/share/plymouth/themes/spinner/keymap-render.png
	]],
		{ THEME = theme_dir }
	)
	return true
end
