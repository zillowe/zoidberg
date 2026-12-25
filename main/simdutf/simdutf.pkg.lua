local version = ZOI.VERSION or "9.4.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the tag; the hash matches Alpine Linux's APKBUILD
-- (sha512; Arch Linux builds the git tag). Upstream signs nothing.
local sha512 =
	"5e86ee1664ec9d6116ced0d896d0f9a7579e7ddafd98db11ace23d98f3d761b116203f512df160e6b0a7696d015a4a92e04183f01d4bb55915c2c217685db254"

-- simdutf, SIMD Unicode transcoding (UTF-8, UTF-16, UTF-32, Latin-1) and
-- Base64, as Arch Linux builds it: the shared library as C++20, with
-- upstream's tests. The kernel is picked at run time (x86-64 and arm64
-- alike). @main/gnome/vte builds against it instead of its bundled copy.
--   main: libsimdutf.so.*
--   dev:  the header, libsimdutf.so, the CMake and pkg-config files

metadata({
	name = "simdutf",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Unicode routines (UTF-8, UTF-16, UTF-32) and Base64 with SIMD",
	website = "https://simdutf.github.io/simdutf/",
	git = "https://github.com/simdutf/simdutf",
	license = "Apache-2.0 OR MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Daniel Lemire, Wojciech Muła and the simdutf contributors",
		website = "https://github.com/simdutf/simdutf",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libsimdutf.so" },
		dev = {},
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
			hints = { dnf = "simdutf", pacman = "simdutf" },
		},
	},
	tags = { "c++", "library", "unicode", "simd", "base64" },
	sources = {
		{
			url = "https://github.com/simdutf/simdutf/archive/v" .. version .. "/simdutf-" .. version .. ".tar.gz",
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
					-- the amalgamation and test generators
					"zoi:@core/python",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@main/simdutf",
				},
			},
		},
	},
})

local src = "simdutf-" .. version
local dev_files = { "usr/include", "usr/lib/libsimdutf.so", "usr/lib/cmake", "usr/lib/pkgconfig" }

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DCMAKE_INSTALL_LIBDIR=lib",
			"-DBUILD_SHARED_LIBS=ON",
			"-DSIMDUTF_CXX_STANDARD=20",
			"-Wno-dev",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/LICENSE-APACHE")
	zlicense(src .. "/LICENSE-MIT")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (Arch Linux's check()), then validation and
		-- UTF-8 to UTF-16 transcoding through the staged library.
		main = [[
			ctest --test-dir build --output-on-failure --parallel "$(nproc)"
			ls "$ROOT"/usr/lib/libsimdutf.so.* >/dev/null
			cat > t.cpp <<'EOF'
#include <simdutf.h>
#include <cstring>
int main() {
	const char *s = "b\xc3\xbc" "cher";
	size_t n = std::strlen(s);
	char16_t out[16];
	if (!simdutf::validate_utf8(s, n) || simdutf::validate_utf8("\xc3", 1))
		return 1;
	size_t w = simdutf::convert_utf8_to_utf16le(s, n, out);
	return w == 6 && out[1] == 0xfc ? 0 : 2;
}
EOF
			c++ -std=c++20 t.cpp -o t -I"$SRC/include" "$(ls "$ROOT"/usr/lib/libsimdutf.so.* | head -n 1)"
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./t
			rm t.cpp t
		]],
		dev = [[
			test -f "$ROOT/usr/include/simdutf.h"
			test -L "$ROOT/usr/lib/libsimdutf.so"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion simdutf)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
