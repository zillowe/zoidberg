local version = ZOI.VERSION or "6.12.1"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Qt's release tarball; the hash matches Fedora's sources file (SHA512).
-- Arch Linux builds the same release from the git tag. Qt does not sign
-- its tarballs.
local sha512 =
	"e2e9761c02da67a722d577b947c1b5a09f923b4493e4c58d5a6a230ea0df39d556d3af3bcf84512a2b529ff4b7aaead181cadf98172296430647ccdd86a42c42"

-- As Arch Linux builds it: the .qm translations of Qt's own strings,
-- compiled with lrelease (@main/kde/qt6/tools), in /usr/share/qt6/translations.

metadata({
	name = "translations",
	repo = "main/kde/qt6",
	version = version,
	revision = "1",
	description = "A cross-platform application and UI framework (Translations)",
	website = "https://www.qt.io",
	git = "https://code.qt.io/qt/qttranslations",
	license = "LGPL-3.0-only OR GPL-2.0-only OR GPL-3.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Qt Company and the Qt Project",
		website = "https://www.qt.io",
	},
	replaces = { "@main/kde/qt6-translations<=6.12.1" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "qt", "qt6", "translations", "i18n" },
	sources = {
		{
			url = "https://download.qt.io/official_releases/qt/"
				.. version:match("^%d+%.%d+")
				.. "/"
				.. version
				.. "/submodules/qttranslations-everywhere-src-"
				.. version
				.. ".tar.xz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cmake",
					"zoi:@core/gcc",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/tools:dev",
				},
			},
		},
	},
})

local src = "qttranslations-everywhere-src-" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DCMAKE_BUILD_TYPE=RelWithDebInfo",
			"-DCMAKE_MESSAGE_LOG_LEVEL=STATUS",
		})
		-- One job, as Arch Linux builds it.
		sh.run([[cmake --build build -j1]])
	end)
end

--- Installs Qt's license texts (the module's and its bundled code's), as
--- Arch Linux does, into the sub-package's license directory.
local function licenses(sub)
	local dir = sub == "main" and "qt6-translations" or ("qt6-translations-" .. sub)
	sh.run([[install -Dm644 "$SRC"/LICENSES/* -t "$ROOT/usr/share/licenses/$DIR"]], { SRC = src, DIR = dir })
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	licenses(sub)
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The compiled catalogs are staged.
		main = [[
			d="$ROOT/usr/share/qt6/translations"
			test -s "$d/qtbase_de.qm"
			test -s "$d/qt_fr.qm"
			test "$(ls "$d"/*.qm | wc -l)" -gt 100
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
