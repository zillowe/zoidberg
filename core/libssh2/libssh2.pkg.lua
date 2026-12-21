local version = ZOI.VERSION or "1.11.1"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
local sha512 =
	"8322b54a522b0cbbb07916d29ec045c08f8ed94bd8abb5e524038640e90a317667a25be46d95b62b101ed726ade0a51a90fb246cf34c045c38f927f4e439e431"
-- Release signing key (Daniel Stenberg), matches Arch's validpgpkeys.
local signing_key = "27EDEAF22F3ABCEB50DB9A125CC908FDB71E12C2"

-- As Arch Linux builds it, with its ten CVE fixes and upstream's tests
-- (without the ones that start an SSH server in Docker, as Arch).

metadata({
	name = "libssh2",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "A library implementing the SSH2 protocol as defined by Internet Drafts",
	website = "https://libssh2.org",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The libssh2 project",
		website = "https://libssh2.org",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libssh2.so.1" },
		hints = { dnf = "libssh2", pacman = "libssh2" },
		-- Where the host lacks it, Zoi (1.31+) installs only its libraries,
		-- privately (lib/zoi-private), for the programs that need them.
		private = true,
	},
	tags = { "c", "library", "ssh", "networking" },
	sources = {
		{
			url = {
				"https://libssh2.org/download/libssh2-" .. version .. ".tar.xz",
				"https://github.com/libssh2/libssh2/releases/download/libssh2-" .. version .. "/libssh2-" .. version .. ".tar.xz",
			},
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
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/openssl",
					"zoi:@core/patch",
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
			"zoi:@core/openssl",
			"zoi:@core/zlib",
		},
	},
})

local src = "libssh2-" .. version

function prepare()
	-- Security fixes carried by Arch Linux on top of 1.11.1 (the latest
	-- release), applied in Arch's order. They only touch C sources, so the
	-- shipped configure is used as is.
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			for p in "$PKGLUADIR"/patches/[0-9][0-9][0-9][0-9]-*.patch; do
				patch -Np1 -i "$p"
			done
		]],
			{ SRC = src }
		)
	end)
end

function build()
	autotools.configure(src, {
		"--disable-static",
		"--disable-docker-tests",
		"--with-crypto=openssl",
		"--with-libz",
	})
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run([[find "$ROOT/usr/lib" -name '*.la' -delete]])
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests (key parsing, crypto self tests, and the auth and
	-- transfer tests that need no server), as Arch Linux runs them; then
	-- the staged library's version.
	autotools.check(src)
	sh.run(
		[[
		test -f "$ROOT/usr/lib/pkgconfig/libssh2.pc"
		grep -q "define LIBSSH2_VERSION *\"$VER\"" "$ROOT/usr/include/libssh2.h"
		w="$(mktemp -d "$PWD/libssh2-test.XXXXXX")"
		cd "$w"
		printf '#include <stdio.h>\n#include <libssh2.h>\nint main(void) { if (libssh2_init(0)) return 1; puts(libssh2_version(0)); libssh2_exit(); return 0; }\n' > t.c
		gcc -I"$ROOT/usr/include" t.c -o t -L"$ROOT/usr/lib" -lssh2
		test "$(LD_LIBRARY_PATH="$ROOT/usr/lib" ./t)" = "$VER"
		cd - >/dev/null
		rm -rf "$w"
	]],
		{ VER = version }
	)
	return true
end
