local version = ZOI.VERSION or "5.15.18"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Qt's last open-source 5.15 release tarball; the hash matches Fedora's
-- sources file (SHA512). Qt does not sign its tarballs.
local sha512 =
	"52a1ca84c01c4a2728d1b7a3168c8d6ffd12f8e8528d729b422d9339a01dcbcb5a768999a252b28b6f4041eb20f874fe74c0389724c54a09ec9dfe42312b4af9"

-- As Arch Linux builds it: the .qm translations of Qt 5's own strings,
-- compiled with lrelease (@main/kde/qt5/tools), in /usr/share/qt/translations.

metadata({
	name = "translations",
	repo = "main/kde/qt5",
	version = version,
	revision = "1",
	description = "A cross-platform application and UI framework (Translations; Qt 5)",
	website = "https://www.qt.io",
	git = "https://invent.kde.org/qt/qt/qttranslations",
	license = "LGPL-3.0-only OR GPL-2.0-only OR GPL-3.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Qt Company, the Qt Project and the KDE Community",
		website = "https://www.qt.io",
	},
	replaces = { "@main/kde/qt5-translations<=5.15.18" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "qt", "qt5", "translations", "i18n" },
	sources = {
		{
			url = "https://download.qt.io/archive/qt/"
				.. version:match("^%d+%.%d+")
				.. "/"
				.. version
				.. "/submodules/qttranslations-everywhere-opensource-src-"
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
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@main/kde/qt5/base:dev",
					"zoi:@main/kde/qt5/tools:dev",
				},
			},
		},
	},
})

local src = "qttranslations-everywhere-src-" .. version

function build()
	once.run("built", function()
		sh.run(
			[[
			mkdir -p build
			cd build
			qmake "../$SRC"
			make -j"$(nproc)"
		]],
			{ SRC = src }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	sh.run(
		[[
		make -C build INSTALL_ROOT="$ROOT" install
	]]
	)
	local dir = sub == "main" and "qt5-translations" or ("qt5-translations-" .. sub)
	sh.run([[install -Dm644 "$SRC"/LICENSE* -t "$ROOT/usr/share/licenses/$DIR"]], { SRC = src, DIR = dir })
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The compiled catalogs are staged.
		main = [[
			d="$ROOT/usr/share/qt/translations"
			test -s "$d/qtbase_de.qm"
			test "$(ls "$d"/*.qm | wc -l)" -gt 100
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
