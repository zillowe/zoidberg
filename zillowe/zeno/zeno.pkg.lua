local version = ZOI.VERSION or "1.6.0"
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
function prepare()
	-- Verified before it is extracted; a mismatch stops the build.
	UTILS.DOWNLOAD(
		url,
		archive,
		"sha512-788863d8168c37837c490100b5114456e6ff92df7b77a1db047b1e9a943f3c4b9893d8231839c70d26f35f98169c4f29f6d234f3cb6102f1ec0446f3c54741f2"
	)
	UTILS.EXTRACT(archive, "source")
end

function package()
	local font_dir = get_font_dir()
	-- Every font in the package's dist/ (1.6.0: 46, italics included).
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
