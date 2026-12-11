local version = ZOI.VERSION or "3.0.2"
local sha512 = "a591eda350ecbf4fe8568b5087f69830df31f36ec67e2a50672aacea9bee16020f374a0bface459aeac1897c048072415ab5962a97034ce6fa413100b2a427fb"
-- Release signing key (Werner Koch, dist signing 2020), matches Arch Linux's
-- validpgpkeys.
local signing_key = "6DAA6E64A76D2840571B4902528897B826403ADA"

metadata({
	name = "libassuan",
	repo = "core",
	version = version,
	revision = "1",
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

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function build()
	cmd(
		[[
		cd "libassuan-$VER"
		./configure \
			--prefix=/usr \
			--enable-maintainer-mode
		make -j"$(nproc)"
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "libassuan-$VER"
		make DESTDIR="$ROOT" install
		install -Dm644 AUTHORS NEWS README ChangeLog -t "$ROOT/usr/share/doc/libassuan/"
	]],
		opts
	)

	zlicense("libassuan-" .. version .. "/COPYING")
	zlicense("libassuan-" .. version .. "/COPYING.LIB")
end

function test()
	cmd([[test -e "$ROOT/usr/lib/libassuan.so.9"]], opts)
	return true
end
