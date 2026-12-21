local version = ZOI.VERSION or "0.19"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (the last release, 2012). Upstream signs
-- nothing; the hash matches Alpine Linux's APKBUILD (sha512).
local sha512 =
	"ec9edb019c477873b01289ba365ad0ed0946505d651c1f6f83a63ef61b3976a5db6439c8a0c74d9a55325db9a3a587ad6f655f8d1af9387b0d08356eccabdb62"

-- As Arch Linux builds it, with its two patches (patches/, from Arch's
-- packaging repository): no tests of undefined attribute bits, and no
-- "many bad sectors" heuristic of its own (Fedora's and Debian's fix for
-- disks reported failing that are not). Arch also runs autoreconf, which the
-- patches (only atasmart.c) do not need; the shipped configure is used.
-- Split into:
--   main: libatasmart.so.4 and the skdump and sktest tools
--   dev:  its headers, libatasmart.so, pkg-config file and the Vala API
-- udisks2 and libblockdev's SMART plugin use it.

metadata({
	name = "libatasmart",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "ATA S.M.A.R.T. reader and parser library",
	website = "https://0pointer.de/blog/projects/being-smart.html",
	git = "https://git.0pointer.net/libatasmart.git",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Lennart Poettering",
		website = "https://0pointer.de/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "skdump", "sktest" },
		dev = {},
	},
	sub_provides = {
		main = { "libatasmart.so" },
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
			libs = { "libatasmart.so.4" },
			hints = { dnf = "libatasmart", pacman = "libatasmart", apt = "libatasmart4" },
		},
	},
	tags = { "c", "library", "storage", "smart", "hardware" },
	sources = {
		{
			url = "https://0pointer.de/public/libatasmart-" .. version .. ".tar.xz",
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
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					-- libudev
					"zoi:@core/systemd",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/systemd:libs",
				},
			},
			dev = {
				required = {
					"zoi:@main/libatasmart",
				},
			},
		},
	},
})

local src = "libatasmart-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libatasmart.so",
	"usr/lib/pkgconfig",
	"usr/share/vala",
}

function prepare()
	sh.run(
		[[
		patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/0001-Dont-test-undefined-bits.patch"
		patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/0002-Drop-our-own-many-bad-sectors-heuristic.patch"
	]],
		{ SRC = src }
	)
end

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--sysconfdir=/etc",
			"--localstatedir=/var",
			"--sbindir=/usr/bin",
			"--disable-static",
		})
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	-- No libtool archive; the README upstream installs as documentation is
	-- left out.
	files.remove({ "usr/lib/libatasmart.la" })
	sh.run([[rm -rf "$ROOT/usr/share/doc"]])
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/LGPL")
end

function test(args)
	local sub = (args and args.sub) or "main"
	-- Upstream has no test suite: the staged library and tools.
	if sub == "main" then
		sh.run([[
			test -e "$ROOT/usr/lib/libatasmart.so.4"
			readelf -d "$ROOT/usr/bin/skdump" | grep -q 'libatasmart.so.4'
			readelf -d "$ROOT/usr/lib/libatasmart.so.4" | grep -q 'libudev'
			test -x "$ROOT/usr/bin/sktest"
		]])
	elseif sub == "dev" then
		sh.run([[
			test -f "$ROOT/usr/include/atasmart.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libatasmart
		]])
	end
	return true
end
