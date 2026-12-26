local version = ZOI.VERSION or "6.8.4"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"e27049e7e42177f731a70175d8abaae8ceebecacc7833073c2a6f188beb860c8b65e50fdb7c6c4e80f6e7ed334a45be925ec81addee5c23807961d22ebec721d"
-- Plasma's release managers, as Arch Linux lists them. Arch Linux also
-- lists David Edmundson's key, bound with SHA-1 self-signatures, and Marco
-- Martin's DSA-1024 key, which Zoi rejects; the releases are signed by
-- the keys below.
local signing_keys = {
	"E0A3EB202F8E57528E13E72FD7574483BB57B18D", -- Jonathan Esk-Riddell
	"58743C0A93487794BC44ECE873C3D7758E7A544A", -- Bhushan Shah
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"BSD-3-Clause",
	"CC0-1.0",
	"LGPL-2.1-only",
	"LGPL-3.0-only",
	"LicenseRef-KDE-Accepted-LGPL",
}

-- KPipeWire, Plasma's PipeWire screencast stream libraries (playback,
-- DMA-BUF import, recording with FFmpeg and VA-API) and QML module, as Arch
-- Linux builds it.
-- Upstream's tests need a running session (Arch Linux builds without them),
-- so test() checks the staged files instead.
--   main: the libraries, QML module and data
--   dev:  the headers, .so links and CMake package

metadata({
	name = "kpipewire",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Components relating to pipewire use in Plasma",
	website = "https://kde.org/plasma-desktop/",
	git = "https://invent.kde.org/plasma/kpipewire",
	license = "BSD-3-Clause AND CC0-1.0 AND LGPL-2.1-only AND LGPL-3.0-only AND LicenseRef-KDE-Accepted-LGPL",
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
			"libKPipeWire.so",
			"libKPipeWireDmaBuf.so",
			"libKPipeWireMonitor.so",
			"libKPipeWireRecord.so",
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
			libs = { "libKPipeWire.so.6" },
			hints = { dnf = "kpipewire", pacman = "kpipewire" },
		},
	},
	tags = { "kde", "plasma", "qt", "pipewire", "screencast", "library" },
	sources = {
		{
			url = "https://download.kde.org/stable/plasma/"
				.. version
				.. "/kpipewire-"
				.. version
				.. ".tar.xz",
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
					"zoi:@core/ffmpeg:dev",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/libdrm",
					"zoi:@core/libva",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/wayland",
					"zoi:@core/wayland-protocols",
					-- epoxy.pc requires x11
					"zoi:@core/xorg/libx11:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/plasma-wayland-protocols",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-declarative:dev",
					"zoi:@main/kde/qt6-tools:dev",
					"zoi:@main/libepoxy",
					"zoi:@main/mesa",
					"zoi:@main/pipewire:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/ffmpeg:libs",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/libdrm",
					"zoi:@core/libva",
					"zoi:@main/kde/kcoreaddons",
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/qt6-base",
					"zoi:@main/kde/qt6-declarative",
					"zoi:@main/libepoxy",
					"zoi:@main/mesa",
					"zoi:@main/pipewire:libs",
				},
			},
			dev = {
				required = {
					"zoi:@core/ffmpeg:dev",
					"zoi:@core/libdrm",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kpipewire",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/libepoxy",
					"zoi:@main/pipewire:dev",
					-- Its CMake package looks for it.
					"zoi:@main/kde/qt6-declarative:dev",
				},
			},
		},
	},
})

local src = "kpipewire-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libKPipeWire.so",
	"usr/lib/libKPipeWireDmaBuf.so",
	"usr/lib/libKPipeWireMonitor.so",
	"usr/lib/libKPipeWireRecord.so",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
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

	for _, l in ipairs(licenses) do
		zlicense(src .. "/LICENSES/" .. l .. ".txt")
	end
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			test -e "$ROOT/usr/lib/libKPipeWire.so.6"
			test -e "$ROOT/usr/lib/libKPipeWireDmaBuf.so.6"
			test -e "$ROOT/usr/lib/libKPipeWireMonitor.so.6"
			test -e "$ROOT/usr/lib/libKPipeWireRecord.so.6"
			test -f "$ROOT/usr/lib/qt6/qml/org/kde/pipewire/monitor/qmldir"
			test -f "$ROOT/usr/lib/qt6/qml/org/kde/pipewire/qmldir"
			test ! -e "$ROOT/usr/lib/libKPipeWire.so"
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -d "$ROOT/usr/include/KPipeWire"
			grep -q "$VER" "$ROOT/usr/lib/cmake/KPipeWire/KPipeWireConfigVersion.cmake"
			test -L "$ROOT/usr/lib/libKPipeWire.so"
			test -L "$ROOT/usr/lib/libKPipeWireDmaBuf.so"
			test -L "$ROOT/usr/lib/libKPipeWireMonitor.so"
			test -L "$ROOT/usr/lib/libKPipeWireRecord.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
