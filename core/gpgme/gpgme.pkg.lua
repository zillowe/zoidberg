local version = ZOI.VERSION or "2.3.1"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
local sha512 =
	"8af9de2977422b223b4b596bd70f790d6c5a1f41b2c19ff0717356b82e0b449f1bf601d0f7b7d9d65186ba182acfb57cf34975461db6feb5e1c4e29bbe858d66"
-- The hash matches Gentoo's Manifest (sha512).
-- Release signing key (Werner Koch, dist signing 2020), matches Arch Linux's
-- validpgpkeys.
local signing_key = "6DAA6E64A76D2840571B4902528897B826403ADA"

-- As Arch Linux's gpgme, only the C library and its tools: Arch Linux
-- builds the C++ (gpgmepp), Qt (qgpgme) and Python (python-gpg) bindings
-- as separate packages from their own sources. Upstream's tests run, as
-- in Arch Linux.
metadata({
	name = "gpgme",
	repo = "core",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "C wrapper library for GnuPG",
	website = "https://www.gnupg.org/related_software/gpgme/",
	license = "GPL-2.0-or-later AND LGPL-2.0-or-later AND LGPL-2.1-or-later AND MIT",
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
		"gnupg-key-manage",
		"gpgme-json",
		"gpgme-tool",
	},
	provides = { "libgpgme.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libgpgme.so.45" },
		hints = { dnf = "gpgme", pacman = "gpgme" },
	},
	tags = { "c", "library", "crypto", "pgp" },
	sources = {
		-- The release tarball (Arch Linux builds the signed git tag; the
		-- tarball is the same release with its generated files included, so
		-- Arch's autoreconf is not needed).
		{
			url = {
				"https://www.gnupg.org/ftp/gcrypt/gpgme/gpgme-" .. version .. ".tar.bz2",
				"https://gnupg.org/ftp/gcrypt/gpgme/gpgme-" .. version .. ".tar.bz2",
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
					"zoi:@core/gnupg",
					"zoi:@core/libassuan",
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
			"zoi:@core/gnupg",
			"zoi:@core/libassuan",
			"zoi:@core/libgpg-error",
		},
	},
})

local src = "gpgme-" .. version

function build()
	-- Arch Linux's options.
	autotools.configure(src, { "--disable-fd-passing", "--disable-static", "--disable-gpgsm-test" })
	autotools.as_needed(src)
	autotools.make(src)
end

function package()
	-- As Arch Linux, without the GLib pkg-config file nothing uses.
	autotools.install(src)
	sh.run([[
		rm "$ROOT/usr/lib/pkgconfig/gpgme-glib.pc"
		rm -f "$ROOT/usr/share/info/dir"
		find "$ROOT/usr/lib" -name '*.la' -delete
	]])
	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.LESSER")
	zlicense(src .. "/LICENSES", "MIT.txt")
end

function test()
	-- Upstream's tests (against the build machine's gnupg), as Arch Linux
	-- runs them, without the JSON secret-key listing test that fails with
	-- current gnupg (Arch Linux's FS#66572); then a program built against
	-- the staged library reports its version and finds the OpenPGP engine.
	sh.run([[sed -i 's#"t-keylist-secret",##' "$SRC/tests/json/t-json.c"]], { SRC = src })
	autotools.check(src)
	sh.run([[
		test -x "$ROOT/usr/bin/gpgme-tool"
		w="$(mktemp -d "$PWD/gpgme-test.XXXXXX")"
		cd "$w"
		cat > t.c <<'C'
#include <stdio.h>
#include <gpgme.h>
int main(void)
{
	const char *v = gpgme_check_version(NULL);
	if (!v || gpgme_engine_check_version(GPGME_PROTOCOL_OpenPGP))
		return 1;
	printf("%s\n", v);
	return 0;
}
C
		gcc -I"$ROOT/usr/include" t.c -o t -L"$ROOT/usr/lib" -lgpgme
		test "$(LD_LIBRARY_PATH="$ROOT/usr/lib" ./t)" = "$VER"
		cd - >/dev/null
		rm -rf "$w"
	]], { VER = version })
	return true
end
