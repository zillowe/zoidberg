local version = ZOI.VERSION or "1.12.5"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
local sha512 =
	"21be06b6c22468252e1199745270a0826df33cdd8b1a6d517baaa0c5b1ae9feeefd9a4e69757ab80626e4295865e90ab8a38fd53681f80bcebbd41760cbcdabe"
-- Release signing key (Werner Koch, dist signing 2020), matches Arch Linux's
-- validpgpkeys. Releases are signed by both Werner Koch and Niibe Yutaka;
-- one valid signature from this key is required.
local signing_key = "6DAA6E64A76D2840571B4902528897B826403ADA"

-- As Arch Linux builds it, with upstream's test suite as Arch runs it.

metadata({
	name = "libgcrypt",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "General purpose cryptographic library based on the code from GnuPG",
	website = "https://www.gnupg.org/related_software/libgcrypt/",
	license = "BSD-3-Clause AND (BSD-3-Clause OR GPL-2.0-only) AND GPL-2.0-or-later AND LGPL-2.0-or-later AND LGPL-2.1-or-later AND X11 AND LicenseRef-scancode-public-domain AND LicenseRef-OCB1",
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
		"dumpsexp",
		"hmac256",
		"mpicalc",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libgcrypt.so.20" },
		hints = { dnf = "libgcrypt", pacman = "libgcrypt" },
	},
	tags = { "c", "library", "crypto" },
	sources = {
		{
			url = {
				"https://www.gnupg.org/ftp/gcrypt/libgcrypt/libgcrypt-" .. version .. ".tar.bz2",
				"https://gnupg.org/ftp/gcrypt/libgcrypt/libgcrypt-" .. version .. ".tar.bz2",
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
			"zoi:@core/glibc",
			"zoi:@core/libgpg-error",
		},
	},
})

local src = "libgcrypt-" .. version

function build()
	-- Arch Linux's options.
	autotools.configure(src, { "--disable-static", "--disable-padlock-support" })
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
	zlicense(src .. "/LICENSES")
end

-- Tests Arch Linux leaves out: they lock secure memory (mlock), which
-- build containers' seccomp filters refuse.
local skipped_tests = { "t-secmem", "t-sexp" }

function test()
	-- Upstream's test suite (known-answer tests of every algorithm, the
	-- FIPS self tests, the benchmarks in check mode), as Arch Linux runs
	-- it, without the skipped tests above (Arch edits them out of
	-- Makefile.am; here the list is passed to make). Then the staged
	-- library's version.
	sh.run(
		[[
		cd "$SRC/tests"
		all="$(printf 'print-tests:\n\t@echo $(TESTS)\n' | make -s -f Makefile -f - print-tests)"
		keep=""
		for t in $all; do
			case " $SKIP " in *" ${t%%.*} "*|*" ${t%%\$*} "*) continue ;; esac
			keep="$keep $t"
		done
		test -n "$keep"
		make -j"$(nproc)" check TESTS="$keep"
	]],
		{ SRC = src, SKIP = table.concat(skipped_tests, " ") }
	)
	sh.run(
		[[
		test -e "$ROOT/usr/lib/libgcrypt.so.20"
		test -f "$ROOT/usr/include/gcrypt.h"
		grep -qx "Version: $VER" "$ROOT/usr/lib/pkgconfig/libgcrypt.pc"
		# hmac256 is built standalone: it prints "standalone", not the
		# version.
		"$ROOT/usr/bin/hmac256" --version >/dev/null
		test "$(printf 'abc' | "$ROOT/usr/bin/hmac256" key | cut -d' ' -f1)" = \
			9c196e32dc0175f86f4b1cb89289d6619de6bee699e4c378e68309ed97a1a6ab
	]],
		{ VER = version }
	)
	return true
end
