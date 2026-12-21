local version = ZOI.VERSION or "1.62"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
local sha512 =
	"4af42ce0f63883cb3ce235562d9a360ed71528473ff2ae6efddffe61ee4cbb7954c55909b4b770243971b9e3eef8eed363fcd326320a929b6fc447baa61375e4"
-- Release signing key (Werner Koch, dist signing 2020), matches Arch Linux's
-- validpgpkeys. Releases are signed by both Werner Koch and Niibe Yutaka;
-- one valid signature from this key is required.
local signing_key = "6DAA6E64A76D2840571B4902528897B826403ADA"

-- As Arch Linux builds it, with its patch and upstream's test suite.

metadata({
	name = "libgpg-error",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Support library for libgcrypt",
	website = "https://www.gnupg.org/related_software/libgpg-error/",
	license = "LGPL-2.1-or-later AND (BSD-3-Clause OR LGPL-2.1-or-later) AND FSFULLR AND GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The GnuPG Project",
		website = "https://www.gnupg.org",
	},
	bins = {
		"gpg-error",
		"gpgrt-config",
		"yat2m",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libgpg-error.so.0" },
		hints = { dnf = "libgpg-error", pacman = "libgpg-error" },
	},
	tags = { "c", "library", "gnupg" },
	sources = {
		{
			url = {
				"https://www.gnupg.org/ftp/gcrypt/libgpg-error/libgpg-error-" .. version .. ".tar.bz2",
				"https://gnupg.org/ftp/gcrypt/libgpg-error/libgpg-error-" .. version .. ".tar.bz2",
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
					-- autoreconf after Arch Linux's configure.ac patch
					-- (autopoint is gettext's)
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/bzip2",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/libtool",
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
		},
	},
})

local src = "libgpg-error-" .. version

function prepare()
	-- Arch Linux's patch: with glibc 2.34 and later, pthread is in libc, so
	-- the library decides whether a program is single-threaded with
	-- __libc_single_threaded (its old weak-symbol check always says
	-- threaded there, which fails t-lock-single-posix). It changes
	-- configure.ac, so the build system is regenerated, as Arch does.
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			patch -Np1 -i "$PKGLUADIR/patches/libgpg-error-1.62-posix-threads-from-libc.patch"
			autoreconf -vfi
		]],
			{ SRC = src }
		)
	end)
end

function build()
	autotools.configure(src)
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run([[
		find "$ROOT/usr/lib" -name '*.la' -delete
		rm -f "$ROOT/usr/share/info/dir"
	]])
	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.LIB")
end

function test()
	-- Upstream's test suite, as Arch Linux runs it; then the staged
	-- gpg-error tool decodes an error code and its symbol.
	autotools.check(src)
	sh.run(
		[[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		e="$ROOT/usr/bin/gpg-error"
		"$e" --version | grep -qF "$VER"
		"$e" GPG_ERR_NO_DATA | grep -q 'No data'
		grep -q 'USE_POSIX_THREADS_FROM_LIBC 1' "$SRC/config.h"
	]],
		{ VER = version, SRC = src }
	)
	return true
end
