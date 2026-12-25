local version = ZOI.VERSION or "1.2.0"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The kernel.org release tarball; the hash matches Alpine Linux's APKBUILD
-- (sha512). Upstream publishes no signature for it.
local sha512 =
	"817177081a229c6253340e5911369aab746bd657d5b3d6a1ef3cf639cceee667bdb677fb0536163468cc9e719c4e81c6beaf42c93e5a56eb52684964b6dd1e23"

-- Streaming of DV, MPEG-2 and audio (IEC 61883) over FireWire on top of
-- libraw1394, which FFADO uses, as Arch Linux builds it, split into main
-- and dev. Arch regenerates the build system (autoreconf) for its own
-- libtool; the release's generated files are used here.

metadata({
	name = "libiec61883",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Streaming DV, MPEG-2 and audio over Linux IEEE 1394 (FireWire)",
	website = "https://ieee1394.docs.kernel.org/en/latest/libiec61883.html",
	git = "https://git.kernel.org/pub/scm/libs/ieee1394/libiec61883.git",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Dan Dennedy, Kristian Hogsberg and the libiec61883 contributors",
		website = "https://ieee1394.docs.kernel.org/en/latest/libiec61883.html",
	},
	-- main: libiec61883.so.0 and the plugctl and plugreport tools
	-- dev: its header, libiec61883.so and pkg-config file
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "plugctl", "plugreport" },
		dev = {},
	},
	sub_provides = {
		main = { "libiec61883.so" },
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
			libs = { "libiec61883.so.0" },
			hints = { dnf = "libiec61883", pacman = "libiec61883", apt = "libiec61883-0" },
		},
	},
	tags = { "c", "library", "firewire", "ieee1394", "audio", "video" },
	sources = {
		{
			url = {
				"https://www.kernel.org/pub/linux/libs/ieee1394/libiec61883-" .. version .. ".tar.xz",
				"https://mirrors.kernel.org/pub/linux/libs/ieee1394/libiec61883-" .. version .. ".tar.xz",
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
					"zoi:@core/gcc",
					"zoi:@core/libraw1394:dev",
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
					"zoi:@core/libiec61883",
					"zoi:@core/libraw1394:dev",
				},
			},
		},
	},
})

local src = "libiec61883-" .. version

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static" })
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	files.remove({ "usr/lib/libiec61883.la" })
	if sub == "main" then
		files.remove({ "usr/include", "usr/lib/libiec61883.so", "usr/lib/pkgconfig" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/libiec61883.so", "usr/lib/pkgconfig" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	-- Talking to devices needs a FireWire controller.
	if sub == "main" then
		sh.run([[
			test -e "$ROOT/usr/lib/libiec61883.so.0"
			readelf -d "$ROOT/usr/lib/libiec61883.so.0" | grep -q 'libraw1394'
		]])
	elseif sub == "dev" then
		sh.run([[
			test -f "$ROOT/usr/include/libiec61883/iec61883.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libiec61883
		]])
	end
	return true
end
