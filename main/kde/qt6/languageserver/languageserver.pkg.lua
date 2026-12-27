local version = ZOI.VERSION or "6.12.1"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Qt's release tarball; the hash matches Fedora's sources file (SHA512).
-- Arch Linux builds the same release from the git tag. Qt does not sign
-- its tarballs.
local sha512 =
	"aa5dabb43f88bd41053067fa084b87410819487c06f359dafb41adcb3d8a2a2fa65ce51933367a536c3caf3650745e066e3a92bd88f525c767e536f78c5a38a3"

-- As Arch Linux builds it: QtLanguageServer and QtJsonRpc, internal static
-- libraries with their headers and CMake packages, that qmlls
-- (@main/kde/qt6/declarative) is built with. Nothing links them at run
-- time, so the package is not split.

metadata({
	name = "languageserver",
	repo = "main/kde/qt6",
	version = version,
	revision = "1",
	description = "An implementation of the Language Server Protocol",
	website = "https://www.qt.io",
	git = "https://code.qt.io/qt/qtlanguageserver",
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
	replaces = { "@main/kde/qt6-languageserver<=6.12.1" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "qt", "qt6", "c++", "library", "lsp" },
	sources = {
		{
			url = "https://download.qt.io/official_releases/qt/"
				.. version:match("^%d+%.%d+")
				.. "/"
				.. version
				.. "/submodules/qtlanguageserver-everywhere-src-"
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
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@main/kde/qt6/base:dev",
		},
	},
})

local src = "qtlanguageserver-everywhere-src-" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DCMAKE_BUILD_TYPE=RelWithDebInfo",
			"-DCMAKE_MESSAGE_LOG_LEVEL=STATUS",
		})
		-- As Arch Linux: the static helper libraries keep regular object
		-- code next to LTO bytecode.
		sh.run([[cmake -S "$SRC" -B build -DCMAKE_CXX_FLAGS="${CXXFLAGS:-} -ffat-lto-objects"]], { SRC = src })
		cmake.build("build")
	end)
end

--- Installs Qt's license texts (the module's and its bundled code's), as
--- Arch Linux does, into the sub-package's license directory.
local function licenses(sub)
	local dir = sub == "main" and "qt6-languageserver" or ("qt6-languageserver-" .. sub)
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
		-- The static libraries and their CMake packages are staged.
		main = [[
			test -f "$ROOT/usr/lib/libQt6LanguageServer.a"
			test -f "$ROOT/usr/lib/libQt6JsonRpc.a"
			test -d "$ROOT/usr/include/qt6/QtLanguageServer"
			test -f "$ROOT/usr/lib/cmake/Qt6LanguageServerPrivate/Qt6LanguageServerPrivateConfig.cmake"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
