local version = ZOI.VERSION or "3.0.2"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
local sha512 =
	"a591eda350ecbf4fe8568b5087f69830df31f36ec67e2a50672aacea9bee16020f374a0bface459aeac1897c048072415ab5962a97034ce6fa413100b2a427fb"
-- Release signing key (Werner Koch, dist signing 2020), matches Arch Linux's
-- validpgpkeys.
local signing_key = "6DAA6E64A76D2840571B4902528897B826403ADA"

-- As Arch Linux builds it (3.0.0 there), from the release tarball, with
-- upstream's tests.

metadata({
	name = "libassuan",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "IPC library used by some GnuPG related software",
	website = "https://www.gnupg.org/related_software/libassuan/",
	license = "FSFULLR AND GPL-2.0-or-later AND LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The GnuPG Project",
		website = "https://www.gnupg.org",
	},
	provides = { "libassuan.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libassuan.so.9" },
		hints = { pacman = "libassuan" },
	},
	tags = { "c", "library", "ipc", "gnupg" },
	sources = {
		-- The release tarball (Arch Linux builds the signed git tag and runs
		-- autogen.sh; the tarball is the same release with its generated files
		-- included).
		{
			url = {
				"https://www.gnupg.org/ftp/gcrypt/libassuan/libassuan-" .. version .. ".tar.bz2",
				"https://gnupg.org/ftp/gcrypt/libassuan/libassuan-" .. version .. ".tar.bz2",
			},
			sha512 = sha512,
			sig = ".sig",
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bzip2",
					"zoi:@core/gcc",
					"zoi:@core/libgpg-error",
					"zoi:@core/make",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/glibc",
			"zoi:@core/libgpg-error",
		},
	},
})

local src = "libassuan-" .. version

function build()
	-- Arch Linux's options.
	autotools.configure(src, { "--enable-maintainer-mode" })
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run(
		[[
		find "$ROOT/usr/lib" -name '*.la' -delete
		rm -f "$ROOT/usr/share/info/dir"
		cd "$SRC"
		install -Dm644 AUTHORS NEWS README ChangeLog -t "$ROOT/usr/share/doc/libassuan/"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.LIB")
end

function test()
	-- Upstream's tests (a client and server talking the Assuan protocol
	-- over pipes and sockets), as Arch Linux runs them; then the staged
	-- library and its pkg-config file.
	autotools.check(src)
	sh.run(
		[[
		test -e "$ROOT/usr/lib/libassuan.so.9"
		test -f "$ROOT/usr/include/assuan.h"
		grep -q "^Version: $VER" "$ROOT/usr/lib/pkgconfig/libassuan.pc"
	]],
		{ VER = version }
	)
	return true
end
