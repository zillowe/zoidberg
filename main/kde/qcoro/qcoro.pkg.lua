local version = ZOI.VERSION or "0.13.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag; the hash matches Alpine Linux's
-- sha512sums. Arch Linux builds the same tag from git. Upstream signs
-- nothing.
local sha512 =
	"bdb7a4080a0baa0c86765b181b9126cb3276c344d402b96683c984af559bd9af834a1e8bc9a63239eb76d0d102430ddfa8262cc72f6962f9d202b5e9a46ffce0"

-- As Arch Linux builds it: QCoro for Qt 6, shared, with the Core, DBus,
-- Network, WebSockets, Qml, Quick and Test integrations. Examples are not
-- built; the tests are not run (Arch Linux does not either: they need a
-- session bus and network servers), so the staged libraries are checked
-- instead.
--   main: libQCoro6*
--   dev:  the headers, .so links, CMake packages and qmake module files

metadata({
	name = "qcoro",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "C++ Coroutines for Qt",
	website = "https://github.com/danvratil/qcoro",
	git = "https://github.com/danvratil/qcoro",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Daniel Vrátil and the QCoro contributors",
		website = "https://qcoro.dvratil.cz/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = {
			"libQCoro6Core.so",
			"libQCoro6DBus.so",
			"libQCoro6Network.so",
			"libQCoro6Qml.so",
			"libQCoro6Quick.so",
			"libQCoro6WebSockets.so",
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
			libs = { "libQCoro6Core.so.0" },
			hints = { dnf = "qcoro-qt6", pacman = "qcoro" },
		},
	},
	tags = { "qt", "qt6", "c++", "library", "coroutines" },
	sources = {
		{
			url = "https://github.com/danvratil/qcoro/archive/v" .. version .. "/qcoro-v" .. version .. ".tar.gz",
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
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-declarative:dev",
					"zoi:@main/kde/qt6-websockets:dev",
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
					"zoi:@core/glibc",
					"zoi:@main/kde/qt6-base",
					"zoi:@main/kde/qt6-declarative",
					"zoi:@main/kde/qt6-websockets",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/qcoro",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-declarative:dev",
					"zoi:@main/kde/qt6-websockets:dev",
				},
			},
		},
	},
})

local src = "qcoro-" .. version
local dev_files = {
	"usr/include/qcoro6",
	"usr/lib/libQCoro6*.so",
	"usr/lib/cmake",
	"usr/lib/qt6/mkspecs",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBUILD_SHARED_LIBS=ON",
			"-DQCORO_BUILD_EXAMPLES=OFF",
			"-DBUILD_TESTING=OFF",
		})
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

	zlicense(src .. "/LICENSES/MIT.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			for l in Core DBus Network Qml Quick WebSockets; do
				test -e "$ROOT/usr/lib/libQCoro6$l.so.0"
			done
			readelf -d "$ROOT/usr/lib/libQCoro6Network.so.0" | grep -q 'libQt6Network'
		]],
		dev = [[
			test -f "$ROOT/usr/include/qcoro6/qcoro/qcorotask.h"
			test -f "$ROOT/usr/lib/cmake/QCoro6/QCoro6Config.cmake"
			test -f "$ROOT/usr/lib/qt6/mkspecs/modules/qt_QCoroCore.pri"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub])
	end
	return true
end
