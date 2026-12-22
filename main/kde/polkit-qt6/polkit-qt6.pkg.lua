local version = ZOI.VERSION or "0.201.1"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature.
local sha512 =
	"04e94b1e92a0a2ecf731d0768e94ebad1bb39c933063c2059ffb1c2e11000ea616c359ed097416c92ef84b071d1cc0ebb942513a5264d33322384b41245c737d"
-- Heiko Becker (listed by Arch Linux); the committed key is
-- keys.openpgp.org's copy.
local signing_keys = {
	"D81C0CB38EB725EF6691C385BB463350D6EF31EF",
}

-- Arch Linux's polkit-qt6 (the Qt 6 half of its polkit-qt pkgbase): the
-- Qt bindings of polkit's core, agent and GUI APIs.
--   main: libpolkit-qt6-{core,gui,agent}-1
--   dev:  the headers, .so links, pkg-config and CMake files

metadata({
	name = "polkit-qt6",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A library that allows developers to access PolicyKit API with a nice Qt-style API",
	website = "https://invent.kde.org/libraries/polkit-qt-1",
	git = "https://invent.kde.org/libraries/polkit-qt-1",
	license = "LGPL-2.0-or-later AND GPL-2.0-or-later AND BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The KDE Community",
		website = "https://kde.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = {
			"libpolkit-qt6-core-1.so",
			"libpolkit-qt6-gui-1.so",
			"libpolkit-qt6-agent-1.so",
		},
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libpolkit-qt6-core-1.so.1" },
			hints = { dnf = "polkit-qt6-1", pacman = "polkit-qt6", apt = "libpolkit-qt6-1-1" },
		},
	},
	tags = { "qt", "qt6", "c++", "library", "polkit", "security" },
	sources = {
		{
			url = "https://download.kde.org/stable/polkit-qt-1/polkit-qt-1-" .. version .. ".tar.xz",
			sha512 = sha512,
			sig = ".sig",
			keys = signing_keys,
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
					"zoi:@core/glib2:devel",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/polkit",
					"zoi:@main/kde/qt6-base:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/polkit",
					"zoi:@main/kde/qt6-base",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/kde/polkit-qt6",
					"zoi:@main/kde/qt6-base:dev",
				},
			},
		},
	},
})

local src = "polkit-qt-1-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libpolkit-qt6-*.so",
	"usr/lib/pkgconfig",
	"usr/lib/cmake",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", { "-DQT_MAJOR_VERSION=6" })
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/LICENSES/LGPL-2.0-or-later.txt")
	zlicense(src .. "/LICENSES/GPL-2.0-or-later.txt")
	zlicense(src .. "/LICENSES/BSD-3-Clause.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			for l in core gui agent; do test -e "$ROOT/usr/lib/libpolkit-qt6-$l-1.so.1"; done
			readelf -d "$ROOT/usr/lib/libpolkit-qt6-core-1.so.1" | grep -q 'libpolkit-gobject-1'
		]],
		dev = [[
			test -f "$ROOT/usr/include/polkit-qt6-1/PolkitQt1/Authority"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion polkit-qt6-core-1)" = "$VER"
			test -f "$ROOT/usr/lib/cmake/PolkitQt6-1/PolkitQt6-1Config.cmake"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
