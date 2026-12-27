local version = ZOI.VERSION or "4.0.1"
local sha512 = "431fa8ab90d6b8cdecc38b1618fd89d040185dec3c1150203e20f40f10a16160058f6b8abddd000f6ecb74f4dc42d9fef8111444f1496ab34c34f6b814ed32b7"
-- Upstream does not sign releases. The hash matches Gentoo's Manifest and
-- Arch Linux's sha512sums, and the file matches the sha256 published on
-- https://www.bytereef.org/mpdecimal/download.html.

metadata({
	name = "mpdecimal",
	repo = "core",
	version = version,
	revision = "2",
	-- Without LTO: with it libmpdec++ no longer exports the inline functions
	-- of its classes (76 symbols it had before).
	build_flags = {
		cflags = { remove = { "-flto=auto", "-ffat-lto-objects" } },
		ldflags = { remove = { "-flto=auto" } },
	},
	debug = { sub_package = true },
	description = "Package for correctly-rounded arbitrary precision decimal floating point arithmetic",
	website = "https://www.bytereef.org/mpdecimal/index.html",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Stefan Krah",
		website = "https://www.bytereef.org/mpdecimal/index.html",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libmpdec++.so.4", "libmpdec.so.4" },
		hints = { dnf = "mpdecimal++ mpdecimal", pacman = "mpdecimal" },
	},
	tags = { "c", "library", "math" },
	sources = {
		{
			url = "https://www.bytereef.org/software/mpdecimal/releases/mpdecimal-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
		-- IBM's decimal arithmetic test cases, which upstream's check
		-- runs (as Arch Linux fetches them). The hash matches Arch's
		-- PKGBUILD (sha512).
		{
			url = {
				"https://speleotrove.com/decimal/dectest.zip",
				"https://distfiles.gentoo.org/distfiles/a5/dectest.zip",
			},
			sha512 = "05f9d12aec1ebfc9ca211b01705b41c5cd1bbc54d9aa6c4799b40fb3ab1835433fd1a277735d26d2530c3793c58b107b3abb1c31f64340e5e9d7856d92c821cf",
			extract = "dectest",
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
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function prepare()
	cmd(
		[[
		mkdir -p "mpdecimal-$VER/tests/testdata"
		cp -f dectest/*.decTest "mpdecimal-$VER/tests/testdata/"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "mpdecimal-$VER"
		./configure --prefix=/usr
		LDXXFLAGS="${LDFLAGS:-}" make -j"$(nproc)"
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "mpdecimal-$VER"
		make DESTDIR="$ROOT" install
	]],
		opts
	)
	zlicense("mpdecimal-" .. version .. "/COPYRIGHT.txt")
end

function test()
	-- Upstream's checks, as Arch Linux's check() runs them: libmpdec and
	-- libmpdec++ against IBM's decimal test cases. Then the staged files.
	cmd(
		[[
		LDXXFLAGS="${LDFLAGS:-}" make -C "mpdecimal-$VER" check
		test -e "$ROOT/usr/lib/libmpdec.so.4"
		test -e "$ROOT/usr/lib/libmpdec++.so.4"
		test -f "$ROOT/usr/include/mpdecimal.h"
		test -f "$ROOT/usr/include/decimal.hh"
		nm -D --defined-only "$ROOT/usr/lib/libmpdec.so.4" | grep -qw mpd_qadd
	]],
		opts
	)
	return true
end
