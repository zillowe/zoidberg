local version = ZOI.VERSION or "2.10.4"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
local sha512 =
	"43546027fb3269d9641bac0d2c5ea50d70e23494e9c00fa77d1404b3e17da9ce5f6a6fb03e84534a4915cf54bbf3c9723d9360cf25ba8abb70d837f7fa9052ab"
-- The hash matches Gentoo's Manifest (sha512). Arch Linux builds the
-- .tar.gz of the same release; upstream signs both, and the .tar.xz is
-- smaller.
-- Release signing key (Nathan Neulinger), matches Arch Linux's
-- validpgpkeys.
local signing_key = "FCE0F8C65F5B2972C2EB55E2350D0B0705E9C3CB"

-- As Arch Linux builds it: no Python bindings, the small word list as the
-- default dictionary, and upstream's checks. Rocky Linux (2.9.11) also
-- ships the full word list as cracklib-dicts and carries patches for 2.9;
-- they are not taken.

metadata({
	name = "cracklib",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Password Checking Library",
	website = "https://github.com/cracklib/cracklib",
	git = "https://github.com/cracklib/cracklib",
	-- CrackLib has been LGPL-2.1 since 2.8.15 (README-LICENSE, COPYING.LIB);
	-- Arch Linux still lists GPL-2.0-or-later.
	license = "LGPL-2.1-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Alec Muffett and the CrackLib contributors",
		website = "https://github.com/cracklib/cracklib",
	},
	bins = {
		"cracklib-check",
		"cracklib-format",
		"cracklib-packer",
		"cracklib-unpacker",
		"cracklib-update",
		"create-cracklib-dict",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libcrack.so.2" },
		hints = { dnf = "cracklib", pacman = "cracklib" },
	},
	tags = { "c", "library", "password", "security" },
	sources = {
		{
			url = "https://github.com/cracklib/cracklib/releases/download/v" .. version .. "/cracklib-" .. version .. ".tar.xz",
			sha512 = sha512,
			sig = ".asc",
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- the checks pack dictionaries compressed each way
					"zoi:@core/bzip2",
					"zoi:@core/gcc",
					"zoi:@core/gzip",
					"zoi:@core/make",
					"zoi:@core/tar",
					"zoi:@core/xz",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/zlib",
		},
	},
})

local src = "cracklib-" .. version

function build()
	autotools.configure(src, { "--sbindir=/usr/bin", "--without-python" })
	autotools.make(src)
end

function package()
	-- As Arch Linux: the small word list linked into /usr/share/dict, and
	-- the default dictionary built from it with the freshly built tools.
	-- Without libtool archives and static libraries (makepkg's !libtool
	-- and !staticlibs).
	autotools.install(src)
	sh.run(
		[[
		find "$ROOT/usr/lib" \( -name '*.la' -o -name '*.a' \) -delete
		mkdir -p "$ROOT/usr/share/dict"
		ln -sf /usr/share/cracklib/cracklib-small "$ROOT/usr/share/dict/cracklib-small"
		cd "$SRC"
		sh ./util/cracklib-format dicts/cracklib-small |
			sh ./util/cracklib-packer "$ROOT/usr/share/cracklib/pw_dict"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/COPYING.LIB")
	zlicense(src .. "/README-LICENSE")
end

function test()
	-- Upstream's checks, as Arch Linux runs them (dictionaries packed
	-- plain and compressed, and in both byte orders, read back alike);
	-- then a program built
	-- against the staged library and dictionary rejects a dictionary word
	-- and accepts a random password.
	autotools.check(src)
	sh.run([[
		test -s "$ROOT/usr/share/cracklib/pw_dict.pwd"
		test -s "$ROOT/usr/share/cracklib/pw_dict.pwi"
		w="$(mktemp -d "$PWD/cracklib-test.XXXXXX")"
		cd "$w"
		cat > t.c <<'C'
#include <stdio.h>
#include <crack.h>
int main(int argc, char **argv)
{
	const char *weak = FascistCheck("password", argv[1]);
	const char *strong = FascistCheck("x7#Lq!9vRz2@kT", argv[1]);
	printf("password: %s\n", weak ? weak : "OK");
	return weak != NULL && strong == NULL ? 0 : 1;
}
C
		gcc -I"$ROOT/usr/include" t.c -o t -L"$ROOT/usr/lib" -lcrack
		LD_LIBRARY_PATH="$ROOT/usr/lib" ./t "$ROOT/usr/share/cracklib/pw_dict"
		cd - >/dev/null
		rm -rf "$w"
	]])
	return true
end
