local version = ZOI.VERSION or "2.0.10"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Fedora's sources file
-- (sha512), and the tarball is checked against its signature with the keys
-- Arch Linux lists.
local sha512 = "98a3b6967d5de3b525420fd61c48d7cfeb36441674e665aa6ef3b616f943c68cb51b727a0aed689ecc84795690d7f5ef260e508a7181a6f23e1752506ad36a04"
-- The Cluster Release Team key, which signs the 2.0.10 tarball (listed by
-- Arch Linux with the libqb release key, whose SHA-1-bound self-signatures
-- Zoi rejects; that key signs nothing here).
local signing_keys = { "746F4C0CA8C2B82ECC0A694808C81B2C6CE95CA7" }

-- A library of client-server building blocks (IPC over shared memory and
-- Unix sockets, logging, loops, maps), as Arch Linux builds it: libqb, the
-- qb-blackbox tool, the doxygen2man helper and the API manual pages
-- (generated with doxygen2man). usbguard's daemon and clients talk over its
-- IPC. Upstream's tests (check) run in test() as Arch Linux runs them.
--   main: the library, tools and manual pages
--   dev:  headers, .so link and pkg-config file

metadata({
	name = "libqb",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library for providing high performance, reusable features for client-server architecture",
	website = "https://github.com/ClusterLabs/libqb",
	git = "https://github.com/ClusterLabs/libqb",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The ClusterLabs contributors",
		website = "https://clusterlabs.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "qb-blackbox", "doxygen2man" },
		dev = {},
	},
	sub_provides = {
		main = { "libqb.so" },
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
			libs = { "libqb.so.100" },
			hints = { dnf = "libqb", pacman = "libqb", apt = "libqb100" },
		},
	},
	tags = { "c", "library", "ipc", "logging" },
	sources = {
		{
			url = "https://github.com/ClusterLabs/libqb/releases/download/v"
				.. version
				.. "/libqb-"
				.. version
				.. ".tar.xz",
			sha512 = sha512,
			sig = ".asc",
			keys = signing_keys,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- The API manual pages (its XML, which doxygen2man reads).
					"zoi:@core/doxygen",
					"zoi:@core/gcc",
					"zoi:@core/libxml2",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/check",
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/libxml2",
				},
			},
			dev = {
				required = {
					"zoi:@main/libqb",
				},
			},
		},
	},
})

local src = "libqb-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libqb.so",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--disable-fatal-warnings",
			"--disable-static",
			"--sbindir=/usr/bin",
			"--localstatedir=/var",
		})
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[find "$ROOT/usr/lib" -name '*.la' -delete]])
	if sub == "main" then
		files.remove(dev_files)
	else
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (check), as Arch Linux runs them, then the
		-- staged library and tools.
		main = [[
			make -C "$SRC/tests" VERBOSE=1 check
			test -e "$ROOT/usr/lib/libqb.so.100"
			test -x "$ROOT/usr/bin/qb-blackbox"
			ls "$ROOT"/usr/share/man/man3/qb*.3* >/dev/null
		]],
		dev = [[
			test -f "$ROOT/usr/include/qb/qbipcs.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libqb)" = "$VER"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
