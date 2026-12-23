local version = ZOI.VERSION or "2026.12"
local once = REQUIRE("once")
local sh = REQUIRE("sh")

-- Parlex Linux's theme for the Limine boot menu, looking like the GRUB one
-- (@main/parlex-grub-theme): a #232530 screen with the Parlex wordmark at
-- the top, the entries on a rounded #282a36 panel and the keys' help below.
--
-- files/mklimine.sh draws the wallpaper at build time, with the wordmark of
-- @core/filesystem and Zeno Sans UI (@main/fonts/zeno); theme.conf holds
-- Limine's options. Limine only reads the boot partition, so Zoi (1.40.0
-- and later) copies the theme there and writes its options into
-- limine.conf when this package or a kernel changes; an older Zoi ignores
-- it. `theme` in system.lua's bootloader({...}) chooses another one.

metadata({
	name = "parlex-limine-theme",
	repo = "main",
	version = version,
	revision = "1",
	description = "Parlex Linux theme for the Limine boot menu",
	website = "https://zillowe.qzz.io/docs/parlex/linux",
	-- No font is shipped: the help line is drawn into the wallpaper.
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
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "boot", "bootloader", "theme", "parlex" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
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
})

local theme_dir = "/usr/share/limine/themes/parlex"

function prepare()
	-- The theme is made from the recipe's files and @core/filesystem's
	-- wordmark.
end

function build()
	once.run("built", function()
		sh.run([[
			bash "$PKGLUADIR/files/mklimine.sh" parlex.png \
				/usr/share/pixmaps/parlex-logo-text-dark.svg
		]])
	end)
end

function package()
	sh.run(
		[[
		install -Dm644 parlex.png "$ROOT$THEME/parlex.png"
		install -Dm644 "$PKGLUADIR/files/theme.conf" "$ROOT$THEME/theme.conf"
	]],
		{ THEME = theme_dir }
	)
	zlicense("${pkgluadir}/files/LICENSE.0BSD", "LICENSE")
end

function test()
	sh.run(
		[[
		d="$ROOT$THEME"
		# The wallpaper theme.conf names is there: a 1200x760 PNG.
		w="$d/$(sed -n 's/^wallpaper: //p' "$d/theme.conf")"
		test "$(head -c 24 "$w" | od -An -tx1 | tr -d ' \n')" = 89504e470d0a1a0a0000000d49484452000004b0000002f8
		# Options only: an entry would end them.
		test -z "$(sed -n '/^\//p' "$d/theme.conf")"
	]],
		{ THEME = theme_dir }
	)
	return true
end
