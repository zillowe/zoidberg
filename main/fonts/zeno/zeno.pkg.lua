local version = ZOI.VERSION or "1.11.0"
-- The release's desktop fonts, which Zeno's own CI builds from its pinned
-- upstream families (renamed, branded and optimised with fonttools). The npm
-- package holds only web fonts (woff2) since 1.9. Chinese, Japanese and Korean
-- have archives of their own (zeno-desktop-{sc,tc,jp,kr}), not packaged.
local url = "https://gitlab.com/api/v4/projects/71664234/packages/generic/zeno/v"
	.. version
	.. "/zeno-desktop.tar.zst"
local archive = "zeno-desktop-" .. version .. ".tar.zst"
local sha512 =
	"4b97b9ce9ff98e95b10c423b7be0e8135f78d4ffe66938e499cbdc86abdafccda5a71bf87e64b3c46ac5f64c079fb8d1c25776e0d97a276a4b7cbfa482025330"

-- Where the fonts go, for the scope this archive is built for (ZOI.scope;
-- PKG.scope is only the recipe's default): the system's font directory, the
-- user's, or the package store for a project.
local function get_font_dir()
	local scope = ZOI.scope or "user"
	if scope == "project" then
		return "${pkgstore}/share/fonts"
	end
	local system = scope == "system"
	if SYSTEM.OS == "linux" then
		return system and "${usrroot}/usr/share/fonts/TTF" or "${usrhome}/.local/share/fonts"
	elseif SYSTEM.OS == "macos" then
		return system and "${usrroot}/Library/Fonts" or "${usrhome}/Library/Fonts"
	elseif SYSTEM.OS == "windows" then
		return system and "${usrroot}/Windows/Fonts"
			or "${usrhome}/AppData/Local/Microsoft/Windows/Fonts"
	end
	return "${pkgstore}/share/fonts"
end

metadata({
	name = "zeno",
	repo = "main/fonts",
	version = version,
	revision = "1",
	description = "The typography system for the Zillowe Foundation",
	website = "https://zillowe.qzz.io/docs/zowdy/zeno",
	git = "https://gitlab.com/zillowe/zillwen/zowdy/zeno",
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
	license = "OFL-1.1",
	types = { "pre-compiled" },
	scope = "system",
	tags = { "zillowe", "zeno", "font", "ttf" },
	platforms = { "linux-amd64", "macos" },
	-- Parlex Linux's own typeface: its installer and boot themes use it, and
	-- the desktops install it (main/parlex/desktop). Fonts work on every
	-- system, so it installs on others too.
	sources = {
		{
			url = url,
			name = archive,
			sha512 = sha512,
			extract = "source",
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {},
			},
		},
	},
})

function package()
	local font_dir = get_font_dir()
	-- Every font in the archive (1.11.0: 22; Flair has no italics since 1.8).
	-- Zeno Serif has every weight in one file since 1.11; its files per weight
	-- (a release archive of their own) must not be installed beside it: they
	-- have the same families and styles.
	local fonts = {
		"ZenoFlairDisplay.ttf",
		"ZenoFlairText.ttf",
		"ZenoMonoCodeItalic.ttf",
		"ZenoMonoCode.ttf",
		"ZenoMonoNerdItalic.ttf",
		"ZenoMonoNerd.ttf",
		"ZenoMonoTerminalItalic.ttf",
		"ZenoMonoTerminal.ttf",
		"ZenoMonoTextItalic.ttf",
		"ZenoMonoText.ttf",
		"ZenoSansDisplayItalic.ttf",
		"ZenoSansDisplay.ttf",
		"ZenoSansTextItalic.ttf",
		"ZenoSansText.ttf",
		"ZenoSansUIItalic.ttf",
		"ZenoSansUI.ttf",
		"ZenoSerifCaptionItalic.ttf",
		"ZenoSerifCaption.ttf",
		"ZenoSerifDisplayItalic.ttf",
		"ZenoSerifDisplay.ttf",
		"ZenoSerifTextItalic.ttf",
		"ZenoSerifText.ttf",
	}

	for _, font in ipairs(fonts) do
		zcp("source/zeno-" .. version .. "/" .. font, font_dir .. "/" .. font)
	end

	-- /usr/share/licenses in system scope, the package store otherwise.
	zlicense("source/zeno-" .. version .. "/LICENSE")
end

function uninstall() end

function test()
	-- Zoi tests the first scope it stages, the user's: look there too.
	local dir = get_font_dir():gsub("%${(%w+)}", {
		pkgstore = LOCATION.PKGSTORE,
		usrhome = LOCATION.HOME,
		usrroot = LOCATION.ROOT,
	})
	-- TrueType files start with the sfnt version 0x00010000. Zeno Serif is
	-- variable (its table directory names fvar), with no file per weight.
	cmd(
		[[
		for f in ZenoSansText ZenoSerifText ZenoMonoCode ZenoFlairDisplay; do
			test "$(od -An -tx1 -N4 "$DIR/$f.ttf" | tr -d ' \n')" = 00010000
		done
		for f in Caption CaptionItalic Display DisplayItalic Text TextItalic; do
			head -c 512 "$DIR/ZenoSerif$f.ttf" | grep -aq fvar
		done
		test "$(ls "$DIR" | grep -c '^ZenoSerif.*\.ttf$')" = 6
	]],
		{ check = true, env = { DIR = dir } }
	)
	return true
end
