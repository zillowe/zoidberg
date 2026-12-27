local version = ZOI.VERSION or "2026.12"
local once = REQUIRE("once")
local sh = REQUIRE("sh")

-- Parlex Linux's GRUB menu theme (GRUB's gfxmenu): a #232530 screen with
-- the Parlex wordmark at the top, the entries on a rounded #282a36 panel,
-- the selected one on a rounded #5754f3 bar in white (the others #c0c0c0),
-- the keys' help at the bottom in #adadad and the countdown under it in
-- #7d7f8f.
--
-- Everything is made at build time by files/mkgrubtheme.sh: the images are
-- drawn as SVG and rendered with rsvg-convert (the rounded panel and bars
-- are GRUB's nine-slice boxes), the wordmark comes from @core/filesystem,
-- and the fonts are Zeno Sans UI, Parlex's typeface (@main/fonts/zeno),
-- converted with grub-mkfont at 14, 18, 24 and 32 pixels. GRUB draws a
-- theme without scaling it, so there are three layouts:
--   theme.txt        the default, for screens from 1024x768 up (made for
--                    1920x1080)
--   theme-1440p.txt  larger, for 2560x1440 and up
--   theme-720p.txt   smaller, for 1366x768 and below
-- Choose another one with GRUB_THEME in /etc/default/grub.
--
-- The theme is turned on by a drop-in (files/parlex-theme.cfg, in
-- /etc/default/grub.d, which @core/grub's grub-mkconfig reads after
-- /etc/default/grub): it sets GRUB_THEME, GRUB_GFXMODE=auto and
-- GRUB_GFXPAYLOAD_LINUX=keep only where /etc/default/grub leaves them
-- unset, and goes away with the package. The hooks then write grub.cfg
-- again (where GRUB is installed), as Zoi's kernel pipeline does with
-- grub-mkconfig. GRUB must be able to read /usr/share (grub-mkconfig skips
-- the theme otherwise, for example on an encrypted root without
-- GRUB_ENABLE_CRYPTODISK); GRUB's signed standalone image for Secure Boot
-- has its own embedded menu and does not use it.

metadata({
	name = "grub-theme",
	repo = "main/parlex",
	version = version,
	revision = "1",
	description = "Parlex Linux theme for the GRUB boot menu",
	website = "https://zillowe.qzz.io/docs/parlex/linux",
	-- The theme and images are this package's; the fonts are Zeno's.
	license = "0BSD AND OFL-1.1",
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
	replaces = { "@main/parlex-grub-theme<=2026.12" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	backup = {
		"${usrroot}/etc/default/grub.d/parlex-theme.cfg",
	},
	tags = { "boot", "bootloader", "theme", "parlex" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- grub-mkfont.
					"zoi:@core/grub",
					-- The Parlex wordmark.
					"zoi:@core/filesystem",
					-- rsvg-convert.
					"zoi:@main/librsvg",
					-- Zeno Sans UI.
					"zoi:@main/fonts/zeno",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/grub",
		},
	},
})

local theme_dir = "/usr/share/grub/themes/parlex"

-- Writes grub.cfg again where GRUB is installed (it has a grub.cfg), as
-- Zoi does after a kernel update. Not fatal: the menu then changes with
-- the next kernel update.
local regenerate = [[
if [ -f /boot/grub/grub.cfg ] && command -v grub-mkconfig >/dev/null 2>&1; then
	grub-mkconfig -o /boot/grub/grub.cfg ||
		echo "grub-mkconfig failed: the boot menu changes the next time grub.cfg is written" >&2
fi
]]

hooks({
	post_install = { regenerate },
	post_upgrade = { regenerate },
	post_remove = { regenerate },
})

function prepare()
	-- The theme is made from the recipe's files, @core/filesystem's
	-- wordmark and Zeno's fonts.
end

function build()
	once.run("built", function()
		sh.run([[
			bash "$PKGLUADIR/files/mkgrubtheme.sh" parlex \
				/usr/share/pixmaps/parlex-logo-text-dark.svg \
				/usr/share/fonts/TTF/ZenoSansUI.ttf
			# licenses/zeno, or fonts-zeno when a Zoi since 1.40 built Zeno.
			cp /usr/share/licenses/*zeno/LICENSE LICENSE.zeno
		]])
	end)
end

function package()
	sh.run(
		[[
		d="$ROOT$THEME"
		install -d "$d"
		install -m644 parlex/*.txt parlex/*.png parlex/*.pf2 "$d/"
		install -Dm644 "$PKGLUADIR/files/parlex-theme.cfg" "$ROOT/etc/default/grub.d/parlex-theme.cfg"
	]],
		{ THEME = theme_dir }
	)
	zlicense("${pkgluadir}/files/LICENSE.0BSD", "LICENSE")
	zlicense("LICENSE.zeno", "LICENSE.fonts")
end

function test()
	sh.run(
		[[
		d="$ROOT$THEME"
		for t in theme.txt theme-1440p.txt theme-720p.txt; do
			test -s "$d/$t"
			# Every image and font a layout names is there.
			for f in $(sed -n 's/.*file = "\(.*\)"/\1/p' "$d/$t"); do
				test -s "$d/$f"
			done
			for p in $(sed -n 's/.*_\(style\|thumb\) = "\(.*\)_\*\.png"/\2/p' "$d/$t"); do
				for s in nw n ne w c e sw s se; do
					test -s "$d/${p}_$s.png"
				done
			done
			for size in $(sed -n 's/.*"Zeno Sans UI Regular \([0-9]*\)".*/\1/p' "$d/$t" | sort -u); do
				test -s "$d/zeno-sans-ui-$size.pf2"
			done
		done
		grep -q 'id = "__timeout__"' "$d/theme.txt"
		grep -q 'selected_item_color = "#ffffff"' "$d/theme.txt"
		# grub-mkfont's names, which the layouts use.
		grep -qa 'Zeno Sans UI Regular 24' "$d/zeno-sans-ui-24.pf2"
		test "$(head -c 12 "$d/zeno-sans-ui-24.pf2" | tail -c 4)" = PFF2
		test "$(head -c 8 "$d/menu-1080p_nw.png" | od -An -tx1 | tr -d ' \n')" = 89504e470d0a1a0a
		# The drop-in only fills in what /etc/default/grub leaves unset.
		c="$ROOT/etc/default/grub.d/parlex-theme.cfg"
		test "$(sh -c ". '$c'; echo \$GRUB_THEME")" = "$THEME/theme.txt"
		test -z "$(sh -c "GRUB_THEME=; . '$c'; echo \$GRUB_THEME")"
		test "$(sh -c "GRUB_GFXMODE=1024x768; . '$c'; echo \$GRUB_GFXMODE")" = 1024x768
	]],
		{ THEME = theme_dir }
	)
	return true
end
