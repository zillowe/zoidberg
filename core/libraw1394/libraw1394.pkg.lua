local version = ZOI.VERSION or "2.1.2"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The kernel.org release tarball; the hash matches Alpine Linux's APKBUILD
-- (sha512). kernel.org signs the uncompressed tar (.tar.sign, Stefan
-- Richter, 955C0098E5C46EF9A152481479F36FB2545D79D0, as Arch Linux checks
-- it), which Zoi cannot verify against the compressed download.
local sha512 =
	"1ef38961b747c4ebb18d823a4c38d5bf019f8bd0ac55547838d153b1899b91ae0ff56f5b6732e309d6975b55725d1ce989917ffcf605cf64f7d33624f54f0567"

-- The user-space interface to the Linux FireWire (IEEE 1394) stack, which
-- libiec61883 and FFADO build on, as Arch Linux builds it, split into main
-- and dev.

metadata({
	name = "libraw1394",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "API to the Linux IEEE 1394 (FireWire) driver",
	website = "https://ieee1394.docs.kernel.org/",
	git = "https://git.kernel.org/pub/scm/libs/ieee1394/libraw1394.git",
	license = "LGPL-2.1-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Stefan Richter, Dan Dennedy and the libraw1394 contributors",
		website = "https://ieee1394.docs.kernel.org/",
	},
	-- main: libraw1394.so.11 and the dumpiso, sendiso and testlibraw tools
	-- dev: its headers, libraw1394.so and pkg-config file
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "dumpiso", "sendiso", "testlibraw" },
		dev = {},
	},
	sub_provides = {
		main = { "libraw1394.so" },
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
			libs = { "libraw1394.so.11" },
			hints = { dnf = "libraw1394", pacman = "libraw1394", apt = "libraw1394-11" },
		},
	},
	tags = { "c", "library", "firewire", "ieee1394", "hardware" },
	sources = {
		{
			url = {
				"https://www.kernel.org/pub/linux/libs/ieee1394/libraw1394-" .. version .. ".tar.xz",
				"https://mirrors.kernel.org/pub/linux/libs/ieee1394/libraw1394-" .. version .. ".tar.xz",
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
				},
			},
			dev = {
				required = {
					"zoi:@core/libraw1394",
				},
			},
		},
	},
})

local src = "libraw1394-" .. version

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
	files.remove({ "usr/lib/libraw1394.la" })
	if sub == "main" then
		files.remove({ "usr/include", "usr/lib/libraw1394.so", "usr/lib/pkgconfig" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/libraw1394.so", "usr/lib/pkgconfig" })
	end

	zlicense(src .. "/COPYING.LIB")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "main" then
		-- Upstream's checks; the tools need a FireWire controller.
		autotools.check(src)
		sh.run([[
			test -e "$ROOT/usr/lib/libraw1394.so.11"
			test -x "$ROOT/usr/bin/dumpiso"
		]])
	elseif sub == "dev" then
		sh.run([[
			test -f "$ROOT/usr/include/libraw1394/raw1394.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libraw1394
		]])
	end
	return true
end
