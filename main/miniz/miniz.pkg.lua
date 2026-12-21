local version = ZOI.VERSION or "3.1.2"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the 3.1.2 tag; the hash matches Gentoo's Manifest
-- (sha512). Arch Linux clones the tag. Upstream does not sign it.
local sha512 =
	"5f553990632cb15d996ccfa92641167863807867baa9ff0b9a94ae0e40daf782df1746e75ea228a93892be1f574c9261838c9edb94e40bbf559ab22f21068c41"

-- miniz, a small zlib/deflate and ZIP library (shader-slang links it),
-- built as Arch Linux builds it with CMake: the shared library. Upstream's
-- tests need its fuzzing corpus and are not part of the release; test()
-- checks a round trip through the staged library.
-- Split into main (libminiz.so.3) and dev (headers, the .so link,
-- pkg-config and CMake files).

metadata({
	name = "miniz",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Compression library implementing zlib (RFC 1950) and deflate (RFC 1951)",
	website = "https://github.com/richgel999/miniz",
	git = "https://github.com/richgel999/miniz",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Rich Geldreich and the miniz contributors",
		website = "https://github.com/richgel999/miniz",
	},
	-- main: libminiz.so.3
	-- dev: the headers, libminiz.so, pkg-config and CMake files
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libminiz.so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libminiz.so.3" },
			hints = { dnf = "miniz", pacman = "miniz", apt = "libminiz3" },
		},
		dev = {
			hints = { dnf = "miniz-devel", pacman = "miniz", apt = "libminiz-dev" },
		},
	},
	tags = { "c", "library", "compression", "zlib", "zip" },
	sources = {
		{
			url = "https://github.com/richgel999/miniz/archive/" .. version .. ".tar.gz",
			name = "miniz-" .. version .. ".tar.gz",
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
					"zoi:@main/miniz",
				},
			},
		},
	},
})

local src = "miniz-" .. version

function build()
	once.run("built", function()
		-- Arch Linux's options; upstream's examples and tests stay off.
		sh.run(
			[[
			cmake -S "$SRC" -B build -G Ninja \
				-DCMAKE_INSTALL_PREFIX=/usr -DCMAKE_INSTALL_LIBDIR=lib -DCMAKE_BUILD_TYPE=None \
				-DBUILD_SHARED_LIBS=ON -DBUILD_EXAMPLES=OFF -DBUILD_TESTS=OFF -DBUILD_FUZZERS=OFF
			cmake --build build -j"$(nproc)"
		]],
			{ SRC = src }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	sh.run([[DESTDIR="$ROOT" cmake --install build]])
	if sub == "main" then
		files.keep({ "usr/lib/libminiz.so.*" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/libminiz.so", "usr/lib/pkgconfig", "usr/lib/cmake" })
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- A buffer compressed and uncompressed through the staged library
		-- (headers from the build tree).
		main = [=[
			T="$(mktemp -d "$PWD/miniz-test.XXXXXX")"
			cat > "$T/t.c" <<'EOF'
#include <miniz.h>
#include <stdio.h>
#include <string.h>
int main(void) {
	const char *in = "zoidberg zoidberg zoidberg zoidberg";
	unsigned char comp[256], out[256];
	mz_ulong clen = sizeof comp, olen = sizeof out;
	if (mz_compress(comp, &clen, (const unsigned char *)in, strlen(in)) != MZ_OK) return 1;
	if (mz_uncompress(out, &olen, comp, clen) != MZ_OK) return 2;
	out[olen] = 0;
	puts((char *)out);
	return 0;
}
EOF
			cc -I"$SRC" -Ibuild "$T/t.c" "$ROOT"/usr/lib/libminiz.so.* -o "$T/t"
			test "$(LD_LIBRARY_PATH="$ROOT/usr/lib" "$T/t")" = "zoidberg zoidberg zoidberg zoidberg"
			rm -rf "$T"
		]=],
		dev = [[
			test -f "$ROOT/usr/include/miniz/miniz.h"
			test -L "$ROOT/usr/lib/libminiz.so"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" miniz
		]],
	}
	sh.run(checks[sub], { SRC = src })
	return true
end
