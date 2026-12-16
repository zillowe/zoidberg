local version = ZOI.VERSION or "1.7.0"
local url = "https://registry.npmjs.org/@zillowe/zeno/-/zeno-" .. version .. ".tgz"
local archive = "zeno-" .. version .. ".tar.gz"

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
	repo = "zillowe",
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
	sources = {
		{
			url = url,
			name = archive,
			sha512 = "7d8cb38167f45be69187e924a96475bf0f5579084190ae10d14c838afbb0f7ae1ab9bbb7d3255936f69baa15bbaff70bb6dd1c6bb1c73cfb79b5b597f41a8b9d",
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
	-- Every font in the package's dist/ (1.7.0: 46, italics included).
	local fonts = {
		"ZenoFlairDisplayItalic.ttf",
		"ZenoFlairDisplay.ttf",
		"ZenoFlairTextItalic.ttf",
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
