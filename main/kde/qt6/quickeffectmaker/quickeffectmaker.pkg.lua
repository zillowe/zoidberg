local version = ZOI.VERSION or "6.12.1"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Qt's release tarball, pinned by the SHA-256 Qt publishes next to it
-- (download.qt.io's .sha256 file): Fedora and Alpine Linux do not package
-- it. Arch Linux builds the same release from the git tag. Qt does not
-- sign its tarballs.
local sha256 =
	"9dad8295b7bdd1bdb02a2d25f6c9dafb2d4bcdfcbf4de78fc0879f09f1933cb1"

-- As Arch Linux builds it: qqem, the shader effect editor, with its QML
-- module. An application, so the package is not split.

metadata({
	name = "quickeffectmaker",
	repo = "main/kde/qt6",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Qt Quick Effect Maker (QQEM) for creating and editing custom shader effects",
	website = "https://www.qt.io",
	git = "https://code.qt.io/qt/qtquickeffectmaker",
	license = "GPL-3.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Qt Company and the Qt Project",
		website = "https://www.qt.io",
	},
	bins = { "qqem6" },
	replaces = { "@main/kde/qt6-quickeffectmaker<=6.12.1" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		files = { "/usr/lib/qt6/bin/qqem" },
		hints = { dnf = "qt6-qtquickeffectmaker", pacman = "qt6-quickeffectmaker" },
	},
	tags = { "qt", "qt6", "shaders", "editor", "gui" },
	sources = {
		{
			url = "https://download.qt.io/official_releases/qt/"
				.. version:match("^%d+%.%d+")
				.. "/"
				.. version
				.. "/submodules/qtquickeffectmaker-everywhere-src-"
				.. version
				.. ".tar.xz",
			sha256 = sha256,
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
					"zoi:@main/kde/qt6/declarative:dev",
					"zoi:@main/kde/qt6/quick3d:dev",
					"zoi:@main/kde/qt6/shadertools:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@main/kde/qt6/base",
			"zoi:@main/kde/qt6/declarative",
			"zoi:@main/kde/qt6/quick3d",
			"zoi:@main/kde/qt6/shadertools",
		},
	},
})

local src = "qtquickeffectmaker-everywhere-src-" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DCMAKE_BUILD_TYPE=RelWithDebInfo",
			"-DCMAKE_MESSAGE_LOG_LEVEL=STATUS",
		})
		cmake.build("build")
	end)
end

--- Installs Qt's license texts (the module's and its bundled code's), as
--- Arch Linux does, into the sub-package's license directory.
local function licenses(sub)
	local dir = sub == "main" and "qt6-quickeffectmaker" or ("qt6-quickeffectmaker-" .. sub)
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
		-- The staged editor links Qt Quick.
		main = [[
			test -x "$ROOT/usr/lib/qt6/bin/qqem"
			test -L "$ROOT/usr/bin/qqem6"
			readelf -d "$ROOT/usr/lib/qt6/bin/qqem" | grep -q 'libQt6Quick'
			test -d "$ROOT/usr/lib/qt6/qml/QtQuickEffectMaker"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
