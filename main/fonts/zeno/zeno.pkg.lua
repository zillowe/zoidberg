local version = ZOI.VERSION or "1.8.2"
local url = "https://registry.npmjs.org/@zillowe/zeno/-/zeno-" .. version .. ".tgz"
local archive = "zeno-" .. version .. ".tar.gz"
-- The npm package's dist/ holds the fonts Zeno's own CI builds from its pinned
-- upstream families (app/build.py: renamed, branded and optimised with
-- fonttools); the hash is the registry's published integrity.
local sha512 =
	"a0d7f1c3ee9249d05bd514673f96fa61f8f6e919b6b42130cd4452ff9b01ea81ded22bca7dd8d1befe9e787030332d7f7aa71ef84dcb8a0850104bbaf5650396"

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
	platforms = { "linux-amd64", "linux-arm64", "macos" },
	-- Parlex Linux's own typeface: its installer and boot themes use it, and
	-- the desktops install it (main/parlex-desktop).
	zoios = true,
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
	-- Every font in the package's dist/ (1.8.2: 44; Flair has no italics
	-- since 1.8).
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
		"ZenoSerifCaptionBoldItalic.ttf",
		"ZenoSerifCaptionBold.ttf",
		"ZenoSerifCaptionItalic.ttf",
		"ZenoSerifCaptionMediumItalic.ttf",
		"ZenoSerifCaptionMedium.ttf",
		"ZenoSerifCaptionSemiBoldItalic.ttf",
		"ZenoSerifCaptionSemiBold.ttf",
		"ZenoSerifCaption.ttf",
		"ZenoSerifDisplayBoldItalic.ttf",
		"ZenoSerifDisplayBold.ttf",
		"ZenoSerifDisplayExtraBoldItalic.ttf",
		"ZenoSerifDisplayExtraBold.ttf",
		"ZenoSerifDisplayItalic.ttf",
		"ZenoSerifDisplayMediumItalic.ttf",
		"ZenoSerifDisplayMedium.ttf",
		"ZenoSerifDisplaySemiBoldItalic.ttf",
		"ZenoSerifDisplaySemiBold.ttf",
		"ZenoSerifDisplay.ttf",
		"ZenoSerifTextBoldItalic.ttf",
		"ZenoSerifTextBold.ttf",
		"ZenoSerifTextExtraBoldItalic.ttf",
		"ZenoSerifTextExtraBold.ttf",
		"ZenoSerifTextItalic.ttf",
		"ZenoSerifTextMediumItalic.ttf",
		"ZenoSerifTextMedium.ttf",
		"ZenoSerifTextSemiBoldItalic.ttf",
		"ZenoSerifTextSemiBold.ttf",
		"ZenoSerifText.ttf",
	}

	for _, font in ipairs(fonts) do
		zcp("source/package/dist/" .. font, font_dir .. "/" .. font)
	end

	-- /usr/share/licenses in system scope, the package store otherwise.
	zlicense("source/package/LICENSE")
end

function uninstall() end

function test()
	-- Fonts in a user's home directory are not staged where the test can
	-- look; check the system and project font directories.
	local scope = ZOI.scope or "user"
	local dir
	if scope == "project" then
		dir = LOCATION.PKGSTORE .. "/share/fonts"
	elseif scope == "system" then
		dir = LOCATION.ROOT .. (SYSTEM.OS == "macos" and "/Library/Fonts" or "/usr/share/fonts/TTF")
	else
		return true
	end
	-- TrueType files start with the sfnt version 0x00010000.
	cmd(
		[[
		for f in ZenoSansText ZenoSerifText ZenoMonoCode ZenoFlairDisplay; do
			test "$(od -An -tx1 -N4 "$DIR/$f.ttf" | tr -d ' \n')" = 00010000
		done
	]],
		{ check = true, env = { DIR = dir } }
	)
	return true
end
