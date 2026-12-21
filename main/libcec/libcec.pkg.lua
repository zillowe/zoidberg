local version = ZOI.VERSION or "8.1.7"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag; the hash matches Gentoo's Manifest,
-- Alpine Linux's APKBUILD and Fedora's sources file (SHA512), and Arch
-- Linux's PKGBUILD (SHA256). Upstream signs nothing.
local sha512 =
	"894a9a2e1a5145f237292608e0790cfa9e4455acd686bf92f3761611f07c8b964638fa941c37594bbcaef81649064a94fe4b77fb88b7283cd5a7f0b563eebd1f"
local sha256 = "e4ac4d1dd3559cf83189d29ab40fc5537b5a2beceb82916ef173dac7e50dbfa0"

-- libCEC, Pulse-Eight's library for HDMI-CEC (controlling TVs and
-- receivers over HDMI: the Pulse-Eight USB adapter, the Linux kernel CEC
-- framework, and the Exynos and Amlogic SoC adapters), as Arch Linux
-- builds it: shared only, with udev adapter detection, XRandR EDID
-- reading, the cec-client tools and the SWIG Python module (with
-- pyCecClient). Its platform code is built in (libCEC 8 no longer uses
-- p8-platform). Plasma Bigscreen (@main/kde/plasma-bigscreen) takes remote
-- control input from TVs with it. Split as Alpine Linux:
--   main:   libcec and the cec-client and cecc-client tools
--   python: the cec Python module and pyCecClient (Arch Linux's python
--           optional dependency)
--   dev:    headers, the .so link, the pkg-config file and CMake package

metadata({
	name = "libcec",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Pulse-Eight's libcec for the Pulse-Eight USB-CEC adapter",
	website = "https://libcec.pulse-eight.com/",
	git = "https://github.com/Pulse-Eight/libcec",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Pulse-Eight Limited",
		website = "https://www.pulse-eight.com/",
	},
	sub_packages = { "main", "python", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "cec-client", "cecc-client" },
		python = { "pyCecClient" },
		dev = {},
	},
	sub_provides = {
		main = { "libcec.so" },
		python = {},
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
			libs = { "libcec.so.8" },
			commands = { "cec-client" },
			hints = { dnf = "libcec", pacman = "libcec", apt = "libcec7" },
		},
	},
	tags = { "c++", "library", "hdmi", "cec", "tv" },
	sources = {
		{
			url = "https://github.com/Pulse-Eight/libcec/archive/libcec-" .. version .. ".tar.gz",
			sha512 = sha512,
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
					"zoi:@core/linux-api-headers",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/swig",
					"zoi:@core/systemd:libs",
					"zoi:@core/xorg/libxrandr:dev",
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
					"zoi:@core/systemd:libs",
					"zoi:@core/xorg/libxrandr",
				},
				optional = {
					"zoi:@main/libcec:python: use cec in Python applications",
				},
			},
			python = {
				required = {
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/python",
					"zoi:@main/libcec",
				},
			},
			dev = {
				required = {
					"zoi:@main/libcec",
				},
			},
		},
	},
})

local src = "libcec-libcec-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libcec.so",
	"usr/lib/cmake",
	"usr/lib/pkgconfig",
}
local python_files = {
	"usr/bin/pyCecClient",
	"usr/lib/python3*",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBUILD_SHARED_LIBS=1",
			"-DDISABLE_STATIC=ON",
			"-DHAVE_LINUX_API=1",
			"-DHAVE_EXYNOS_API=1",
			"-DHAVE_AOCEC_API=1",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		files.remove(dev_files)
		files.remove(python_files)
	elseif sub == "python" then
		files.keep(python_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/LICENSE.md")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged tool lists the adapters (the builder has none).
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			readelf -d "$ROOT/usr/lib/libcec.so.$VER" | grep -q 'SONAME.*libcec\.so\.8'
			readelf -d "$ROOT/usr/lib/libcec.so.$VER" | grep -q 'libudev'
			"$ROOT/usr/bin/cec-client" -l | grep -q 'Found devices'
			test ! -e "$ROOT/usr/include"
		]],
		python = [[
			site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
			test -x "$ROOT/usr/bin/pyCecClient"
			ls "$site"/cec.py >/dev/null
		]],
		dev = [[
			test -f "$ROOT/usr/include/libcec/cec.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libcec)" = "$VER"
			test -L "$ROOT/usr/lib/libcec.so"
		]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
