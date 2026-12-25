local version = ZOI.VERSION or "0.5.4"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The hash matches Alpine Linux's APKBUILD (sha512) for upstream's release
-- tarball. Upstream publishes no signature.
local sha512 =
	"ef07631cd2de9b79dec9d81247d705be318101e8f8a1fe007b946ffab3dfe7b97f392144614d867ef6b2315b6c0e82d53e915f07855d4e21401645293e18842a"

-- As Arch Linux builds it: regenerated autotools, on libraw1394, with the
-- dvcont, mkrfc2734 and panelctl tools. Split:
--   main: libavc1394.so.0, librom1394.so.0 and the tools
--   dev:  the headers, .so links and the pkg-config file
-- core/ffmpeg links it (--enable-libiec61883, the FireWire DV/HDV input).

metadata({
	name = "libavc1394",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library for the 1394 Trade Association AV/C (FireWire) command set",
	website = "https://sourceforge.net/projects/libavc1394/",
	license = "GPL-2.0-or-later AND LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Dan Dennedy and the libavc1394 contributors",
		website = "https://sourceforge.net/projects/libavc1394/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "dvcont", "mkrfc2734", "panelctl" },
		dev = {},
	},
	sub_provides = {
		main = { "libavc1394.so", "librom1394.so" },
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
			libs = { "libavc1394.so.0", "librom1394.so.0" },
			hints = { dnf = "libavc1394", pacman = "libavc1394", apt = "libavc1394-0" },
		},
	},
	tags = { "c", "library", "cli", "firewire", "video" },
	sources = {
		{
			url = {
				"https://downloads.sourceforge.net/libavc1394/libavc1394-" .. version .. ".tar.gz",
				"https://distfiles.gentoo.org/distfiles/dc/libavc1394-" .. version .. ".tar.gz",
			},
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/gcc",
					"zoi:@core/libraw1394:dev",
					"zoi:@core/libtool",
					"zoi:@core/make",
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
					"zoi:@core/libraw1394",
				},
			},
			dev = {
				required = {
					"zoi:@core/libavc1394",
					"zoi:@core/libraw1394:dev",
				},
			},
		},
	},
})

local src = "libavc1394-" .. version

function build()
	once.run("built", function()
		sh.run([[cd "$SRC" && autoreconf -fiv]], { SRC = src })
		autotools.configure(src, { "--sysconfdir=/etc", "--localstatedir=/var", "--disable-static" })
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, then each sub-package keeps its files; no libtool
	-- archives.
	autotools.install(src)
	files.remove({ "usr/lib/*.la" })
	if sub == "main" then
		files.keep({ "usr/lib/libavc1394.so.*", "usr/lib/librom1394.so.*", "usr/bin", "usr/share/man" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/libavc1394.so", "usr/lib/librom1394.so", "usr/lib/pkgconfig" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			readelf -d "$ROOT/usr/lib/libavc1394.so.0" | grep -q 'libraw1394'
			readelf -Ws --dyn-syms "$ROOT/usr/lib/libavc1394.so.0" | grep -q ' avc1394_send_command$'
			test -x "$ROOT/usr/bin/dvcont"
		]],
		dev = [[
			test -f "$ROOT/usr/include/libavc1394/avc1394.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libavc1394)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
