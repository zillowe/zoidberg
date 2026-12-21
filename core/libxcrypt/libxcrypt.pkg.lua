local version = ZOI.VERSION or "4.5.2"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
local sha512 =
	"87b363e2bdc03ea993a9d154eb59a75ef77edd0490a9b58d443de4e1b4eec5196408a1eb9b739718fd92f565fe5157469c1ea3d336a4a54ac0947750b16c44c1"
-- Release signing key (Björn Esser), as published with the release.
local signing_key = "678CE3FEE430311596DB8C16F52E98007594C21D"

-- As Arch Linux builds it (libxcrypt and libxcrypt-compat), with
-- upstream's test suite as Arch runs it.

metadata({
	name = "libxcrypt",
	repo = "core",
	version = version,
	revision = "5",
	debug = { sub_package = true },
	description = "Modern library for one-way hashing of passwords",
	website = "https://github.com/besser82/libxcrypt/",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Björn Esser",
		website = "https://github.com/besser82/libxcrypt/",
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
			libs = { "libcrypt.so.2" },
			hints = { dnf = "libxcrypt", pacman = "libxcrypt" },
		},
		compat = {
			libs = { "libcrypt.so.1" },
			hints = { dnf = "libxcrypt-compat" },
		},
	},
	sub_packages = { "main", "compat" },
	main_subs = { "main" },
	tags = { "c", "library", "password", "crypto" },
	sources = {
		{
			url = "https://github.com/besser82/libxcrypt/releases/download/v" .. version .. "/libxcrypt-" .. version .. ".tar.xz",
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
					-- Arch packaging assumes the base-devel group
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/perl",
					"zoi:@core/tar",
					"zoi:@core/xz",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
				},
			},
			compat = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/libxcrypt",
				},
			},
		},
	},
})

local src = "libxcrypt-" .. version

function build()
	-- Arch Linux's two builds, once for both sub-packages: the library
	-- without the obsolete API, and the compat build with glibc's.
	-- GCC 16 with glibc's C23 strchr() flags -Wdiscarded-qualifiers in the
	-- yescrypt sources, which upstream builds with -Werror (configure has no
	-- switch for it), so just that warning is demoted.
	once.run("built", function()
		sh.run(
			[[
			mkdir -p build-libxcrypt build-libxcrypt-compat
			export CFLAGS="${CFLAGS:--O2 -pipe} -Wno-error=discarded-qualifiers"
			for v in no glibc; do
				[ "$v" = no ] && dir=build-libxcrypt || dir=build-libxcrypt-compat
				(
					cd "$dir"
					"../$SRC/configure" \
						--prefix=/usr \
						--disable-static \
						--enable-hashes=strong,glibc \
						--enable-obsolete-api="$v" \
						--disable-failure-tokens
					make -j"$(nproc)"
				)
			done
		]],
			{ SRC = src }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"
	-- Both sub-packages ship libcrypt: LGPL-2.1 text plus the per-file
	-- license inventory.
	zlicense(src .. "/COPYING.LIB")
	zlicense(src .. "/LICENSING")
	if sub == "compat" then
		-- The legacy API (libcrypt.so.1) only; headers and development
		-- files come from main.
		sh.run([[
			make -C build-libxcrypt-compat DESTDIR="$ROOT" install
			rm -rf "$ROOT/usr/include" "$ROOT/usr/share" "$ROOT/usr/lib/pkgconfig"
			rm -f "$ROOT"/usr/lib/lib*.so "$ROOT"/usr/lib/*.la
		]])
	else
		sh.run([[
			make -C build-libxcrypt DESTDIR="$ROOT" install
			rm -f "$ROOT"/usr/lib/*.la
		]])
	end
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "compat" then
		sh.run([[test -e "$ROOT/usr/lib/libcrypt.so.1"]])
		return true
	end
	-- Upstream's test suite (every hashing method's known answers), as Arch
	-- Linux runs it; then a program built against the staged library hashes
	-- a password with yescrypt and verifies it.
	sh.run([[make -C build-libxcrypt -j"$(nproc)" check]])
	sh.run([[
		test -e "$ROOT/usr/lib/libcrypt.so.2"
		w="$(mktemp -d "$PWD/libxcrypt-test.XXXXXX")"
		cd "$w"
		cat > t.c <<'C'
#include <string.h>
#include <crypt.h>
int main(void)
{
	const char *salt = crypt_gensalt("$y$", 0, NULL, 0);
	if (!salt)
		return 1;
	char hash[CRYPT_OUTPUT_SIZE];
	strcpy(hash, crypt("zoi-password", salt));
	if (strncmp(hash, "$y$", 3))
		return 2;
	if (strcmp(crypt("zoi-password", hash), hash))
		return 3;
	return strcmp(crypt("wrong", hash), hash) ? 0 : 4;
}
C
		gcc -I"$ROOT/usr/include" t.c -o t -L"$ROOT/usr/lib" -lcrypt
		LD_LIBRARY_PATH="$ROOT/usr/lib" ./t
		cd - >/dev/null
		rm -rf "$w"
	]])
	return true
end
