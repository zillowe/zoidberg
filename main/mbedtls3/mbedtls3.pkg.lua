local version = ZOI.VERSION or "3.6.8"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (it carries the mbedtls-framework submodule
-- and the generated sources); the hash matches Alpine Linux's mbedtls3
-- APKBUILD (sha512). Arch Linux builds the git tag; releases are not
-- signed.
local sha512 =
	"3d306b704a1bc95497e40998678a99c8a68aee79997092cd43f844ac02933c1ca164ac8d81976a36b607f7905d1d71d29eb062533c57ea6d77e1aec8956dc3a1"

-- Mbed TLS 3.6, the long-term support branch, as Arch Linux's mbedtls3
-- builds it: threading (pthread) turned on in the configuration (and SSE2
-- on x86_64 only), shared and static libraries, the headers in
-- /usr/include/mbedtls3 and the development files in /usr/lib/mbedtls3 so
-- Mbed TLS 4 can sit beside it, the shared libraries also linked into
-- /usr/lib, and upstream's sample programs renamed mbedtls3_*; with
-- upstream's test suite. @core/librist uses it (Mbed TLS 4 dropped the
-- APIs librist needs).
--   main:  libmbedcrypto.so.16, libmbedtls.so.21, libmbedx509.so.7
--   dev:   the headers, the .so links, static libraries, CMake and
--          pkg-config files (under mbedtls3/)
--   tools: the sample programs (mbedtls3_*)

metadata({
	name = "mbedtls3",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Portable, easy to use TLS library (3.6 long-term support branch)",
	website = "https://www.trustedfirmware.org/projects/mbed-tls/",
	git = "https://github.com/Mbed-TLS/mbedtls",
	license = "Apache-2.0 OR GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Mbed TLS contributors",
		website = "https://github.com/Mbed-TLS/mbedtls",
	},
	sub_packages = { "main", "dev", "tools" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		tools = {},
	},
	sub_provides = {
		main = { "libmbedcrypto.so", "libmbedtls.so", "libmbedx509.so" },
		dev = {},
		tools = {},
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
			libs = { "libmbedtls.so.21", "libmbedcrypto.so.16", "libmbedx509.so.7" },
			hints = { pacman = "mbedtls3" },
		},
	},
	tags = { "c", "library", "tls", "crypto", "security" },
	sources = {
		{
			url = "https://github.com/Mbed-TLS/mbedtls/releases/download/mbedtls-"
				.. version
				.. "/mbedtls-"
				.. version
				.. ".tar.bz2",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cmake",
					"zoi:@core/gcc",
					"zoi:@core/ninja",
					-- configuration edits and the test suite's generators
					"zoi:@core/python",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@main/mbedtls3",
				},
			},
			tools = {
				required = {
					"zoi:@core/glibc",
					"zoi:@main/mbedtls3",
				},
			},
		},
	},
})

local src = "mbedtls-" .. version
local dev_files = { "usr/include", "usr/lib/mbedtls3" }

function prepare()
	once.run("prepared", function()
		-- Arch Linux's configuration: thread-safe contexts, and the SSE2
		-- multiplication on x86_64 (the option is x86 assembly).
		sh.run(
			[[
			cd "$SRC"
			python3 scripts/config.py set MBEDTLS_THREADING_C
			python3 scripts/config.py set MBEDTLS_THREADING_PTHREAD
			if [ "$ARCH" = amd64 ]; then
				python3 scripts/config.py set MBEDTLS_HAVE_SSE2
			fi
		]],
			{ SRC = src, ARCH = SYSTEM.ARCH }
		)
	end)
end

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DCMAKE_INSTALL_INCLUDEDIR=include/mbedtls3",
			"-DCMAKE_INSTALL_LIBDIR=lib/mbedtls3",
			"-DCMAKE_SKIP_RPATH=ON",
			"-DUSE_SHARED_MBEDTLS_LIBRARY=ON",
			"-DUSE_STATIC_MBEDTLS_LIBRARY=ON",
			"-Wno-dev",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	-- Arch Linux's layout: the programs renamed, the shared libraries
	-- linked into /usr/lib.
	sh.run([[
		for p in "$ROOT"/usr/bin/*; do
			mv "$p" "$ROOT/usr/bin/mbedtls3_$(basename "$p")"
		done
		chmod 644 "$ROOT"/usr/lib/mbedtls3/*.a
		for l in "$ROOT"/usr/lib/mbedtls3/lib*.so.*; do
			ln -sf "mbedtls3/$(basename "$l")" "$ROOT/usr/lib/$(basename "$l")"
		done
	]])
	if sub == "main" then
		files.keep({ "usr/lib/libmbedcrypto.so.*", "usr/lib/libmbedtls.so.*", "usr/lib/libmbedx509.so.*", "usr/lib/mbedtls3/lib*.so.*" })
	elseif sub == "dev" then
		files.keep(dev_files)
		sh.run([[rm -f "$ROOT"/usr/lib/mbedtls3/lib*.so.*]])
	elseif sub == "tools" then
		files.keep({ "usr/bin" })
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's test suite (as Arch Linux's check()), then a SHA-256
		-- and a TLS configuration through the staged libraries.
		main = [[
			LD_LIBRARY_PATH="$PWD/build/library" ctest --test-dir build --output-on-failure
			test -e "$ROOT/usr/lib/libmbedtls.so.21"
			cat > t.c <<'EOF'
#include <mbedtls/sha256.h>
#include <mbedtls/ssl.h>
#include <string.h>
int main(void) {
	unsigned char h[32];
	static const unsigned char want[4] = { 0xba, 0x78, 0x16, 0xbf };
	mbedtls_ssl_config conf;
	if (mbedtls_sha256((const unsigned char *) "abc", 3, h, 0) != 0)
		return 1;
	mbedtls_ssl_config_init(&conf);
	if (mbedtls_ssl_config_defaults(&conf, MBEDTLS_SSL_IS_CLIENT,
			MBEDTLS_SSL_TRANSPORT_STREAM, MBEDTLS_SSL_PRESET_DEFAULT) != 0)
		return 2;
	mbedtls_ssl_config_free(&conf);
	return memcmp(h, want, 4) == 0 ? 0 : 3;
}
EOF
			cc t.c -o t -I"$SRC/include" -L"$ROOT/usr/lib" -l:libmbedtls.so.21 -l:libmbedx509.so.7 -l:libmbedcrypto.so.16
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./t
			rm t.c t
		]],
		dev = [[
			test -f "$ROOT/usr/include/mbedtls3/mbedtls/ssl.h"
			test -f "$ROOT/usr/lib/mbedtls3/cmake/MbedTLS/MbedTLSConfig.cmake"
			test -f "$ROOT/usr/lib/mbedtls3/libmbedtls.a"
			test "$(readlink "$ROOT/usr/lib/mbedtls3/libmbedtls.so")" != ""
			test "$(pkg-config --with-path="$ROOT/usr/lib/mbedtls3/pkgconfig" --modversion mbedtls)" = "$VER"
		]],
		tools = [[
			LD_LIBRARY_PATH="$PWD/build/library" "$ROOT/usr/bin/mbedtls3_selftest"
			test -x "$ROOT/usr/bin/mbedtls3_ssl_client2"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
