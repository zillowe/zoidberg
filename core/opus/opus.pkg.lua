local version = ZOI.VERSION or "1.6.1"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The hash matches Gentoo's Manifest. Upstream publishes no signature.
local sha512 =
	"93742e86b2eb222808a5055e62627d142e6e7347b3d5aebb4d39b45df78ed7d437746c51eb24d724a7c865d064e9d16f4541a4ce6a82fcf7dcc23427d2252e16"

-- As Rocky Linux's opus and opus-devel.

metadata({
	name = "opus",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Codec for interactive speech and audio over the internet",
	website = "https://www.opus-codec.org/",
	git = "https://gitlab.xiph.org/xiph/opus",
	-- As Rocky Linux: BSD-3-Clause, with BSD-2-Clause parts.
	license = "BSD-3-Clause AND BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Xiph.Org Foundation",
		website = "https://www.xiph.org/",
	},
	-- main: libopus.so.0
	-- dev: its headers, libopus.so, pkg-config file and opus.m4
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libopus.so" },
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
			libs = { "libopus.so.0" },
			hints = { dnf = "opus", pacman = "opus", apt = "libopus0" },
		},
	},
	tags = {
		"c",
		"library",
		"audio",
		"codec",
		"xiph",
	},
	sources = {
		{
			url = "https://downloads.xiph.org/releases/opus/opus-" .. version .. ".tar.gz",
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
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@core/opus",
				},
			},
		},
	},
})

local src = "opus-" .. version

function build()
	once.run("built", function()
		-- As Arch Linux: the custom modes, and the neural speech features
		-- (deep packet loss concealment, DRED, OSCE), whose model data the
		-- release carries. No documentation (Doxygen) build.
		meson.setup(src, "build", {
			"-Dasm=disabled",
			"-Dcustom-modes=true",
			"-Ddeep-plc=enabled",
			"-Ddred=enabled",
			"-Dosce=enabled",
			"-Ddocs=disabled",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, then each sub-package keeps its files (as Rocky
	-- Linux's %files lists them); no libtool archives.
	meson.install("build")
	if sub == "main" then
		files.keep({ "usr/lib/libopus.so.*" })
	elseif sub == "dev" then
		files.remove({ "usr/lib/libopus.so.*" })
		sh.run([[install -Dm644 "$SRC/opus.m4" -t "$ROOT/usr/share/aclocal"]], { SRC = src })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			meson test -C build --print-errorlogs
			test -e "$ROOT/usr/lib/libopus.so.0"
		]],
		dev = [[
			test -f "$ROOT/usr/include/opus/opus.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" opus
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
