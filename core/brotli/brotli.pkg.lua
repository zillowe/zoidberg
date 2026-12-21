local version = ZOI.VERSION or "1.2.1"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- GitHub's archive of the tag; upstream signs nothing. The testdata
-- archive, which the tag's archive leaves out, is the release's asset; its
-- sha256 matches the digest GitHub lists for it.
local sha512 =
	"460591287d428c8b5a8a2766b5b424d14501fcda12c7118b8f3cc4bfae44b90ac75ca156557f07b6e22542612724d904533e5f70019be07dbbb604c46f03ab69"
local testdata_sha512 =
	"06ce7e7fa9590b18d4fdb5c746ba8058fdbada9c80523f61619a561831f8cbe3c747db2ef9e5a26a54135c02184d684c8bffea2749c66b44b296cc536da76716"

-- As Arch Linux builds it: a Release build of the shared libraries and the
-- brotli program, the Python module from its wheel (with its own copy of
-- the C sources, as Arch and Rocky Linux), and upstream's tests as Arch
-- runs them. Split as Rocky Linux's brotli, libbrotli, brotli-devel and
-- python3-brotli:
--   main:   the brotli program and its manual page
--   libs:   libbrotlicommon, libbrotlidec and libbrotlienc
--   dev:    their headers, .so links, pkg-config files and manual pages
--   python: the Python module
-- Rocky Linux's patches (for 1.1.0) are in 1.2.1: its 1.2.0 release has
-- the CVE-2025-6176 fix, and 1.2.1 detects invalid streams earlier.

metadata({
	name = "brotli",
	repo = "core",
	version = version,
	revision = "4",
	debug = { sub_package = true },
	description = "Generic-purpose lossless compression algorithm",
	website = "https://github.com/google/brotli",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Google",
		website = "https://github.com/google/brotli",
	},
	sub_packages = { "main", "libs", "dev", "python" },
	main_subs = { "main" },
	sub_bins = {
		main = { "brotli" },
		libs = {},
		dev = {},
		python = {},
	},
	sub_provides = {
		main = {},
		libs = { "libbrotlicommon.so", "libbrotlidec.so", "libbrotlienc.so" },
		dev = {},
		python = {},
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
			commands = { "brotli" },
			hints = { dnf = "brotli", pacman = "brotli", apt = "brotli" },
		},
		libs = {
			libs = { "libbrotlicommon.so.1", "libbrotlidec.so.1", "libbrotlienc.so.1" },
			hints = { dnf = "libbrotli", pacman = "brotli", apt = "libbrotli1" },
		},
	},
	tags = { "c", "library", "cli", "compression" },
	sources = {
		{
			url = "https://github.com/google/brotli/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "brotli-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
		{
			-- tests/testdata, unpacked into the source tree.
			url = "https://github.com/google/brotli/releases/download/v" .. version .. "/testdata.txz",
			name = "brotli-testdata-" .. version .. ".tar.xz",
			sha512 = testdata_sha512,
			extract = "brotli-" .. version,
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
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/brotli:libs",
					"zoi:@core/glibc",
				},
			},
			libs = {
				required = {
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@core/brotli:libs",
				},
			},
			python = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/python",
				},
			},
		},
	},
})

local src = "brotli-" .. version

function build()
	once.run("built", function()
		python.build(src)
		-- A Release build, as Arch Linux: the build type adds the
		-- optimisation flags (over the module's None). Only shared
		-- libraries are built, so Arch's -ffat-lto-objects (for static
		-- ones) is not needed.
		cmake.configure(src, src .. "/build", {
			"-DCMAKE_BUILD_TYPE=Release",
			"-DBUILD_SHARED_LIBS=ON",
		})
		cmake.build(src .. "/build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	if sub == "python" then
		python.install(src)
	else
		-- Installed whole, then each sub-package keeps its files, as Rocky
		-- Linux's %files lists them.
		cmake.install(src .. "/build")
		sh.run(
			[[
			cd "$SRC"
			for man in docs/*.?; do
				install -Dm644 "$man" "$ROOT/usr/share/man/man${man##*.}/${man##*/}"
			done
		]],
			{ SRC = src }
		)
		if sub == "main" then
			files.keep({ "usr/bin/brotli", "usr/share/man/man1/brotli.1" })
		elseif sub == "libs" then
			files.keep({ "usr/lib/libbrotli*.so.*" })
		elseif sub == "dev" then
			files.keep({
				"usr/include/brotli",
				"usr/lib/libbrotli*.so",
				"usr/lib/pkgconfig/libbrotli*.pc",
				"usr/share/man/man3",
			})
		end
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "main" then
		-- Upstream's tests as Arch Linux runs them: the Python module's
		-- unit tests against the module just built, and CTest's round
		-- trips and compatibility checks of the brotli program on
		-- upstream's test data. Then the staged program.
		sh.run(
			[[
			cd "$SRC"
			lib="$(echo "$PWD"/bin/lib.linux-*)"
			PYTHONPATH="$lib" python -m unittest discover python "*_test.py"
		]],
			{ SRC = src }
		)
		cmake.test(src .. "/build", { "--stop-on-failure" })
		sh.run([[
			echo hello | LD_LIBRARY_PATH="$PWD/$SRC/build" "$ROOT/usr/bin/brotli" -c |
				LD_LIBRARY_PATH="$PWD/$SRC/build" "$ROOT/usr/bin/brotli" -dc | grep -qx hello
		]], { SRC = src })
	elseif sub == "libs" then
		sh.run([[
			for l in common dec enc; do
				test -e "$ROOT/usr/lib/libbrotli$l.so.1"
			done
		]])
	elseif sub == "dev" then
		-- A program builds against the headers and round-trips a string
		-- through the libraries.
		sh.run(
			[[
			test -f "$ROOT/usr/lib/pkgconfig/libbrotlienc.pc"
			cat > brotli-test.c <<'C'
#include <stdio.h>
#include <string.h>
#include <brotli/decode.h>
#include <brotli/encode.h>
int main(void)
{
	const char *in = "zoi zoi zoi zoi zoi zoi zoi zoi";
	uint8_t packed[256], out[256];
	size_t packed_size = sizeof(packed), out_size = sizeof(out);
	if (!BrotliEncoderCompress(BROTLI_DEFAULT_QUALITY, BROTLI_DEFAULT_WINDOW, BROTLI_MODE_TEXT,
			strlen(in), (const uint8_t *)in, &packed_size, packed))
		return 1;
	if (BrotliDecoderDecompress(packed_size, packed, &out_size, out) != BROTLI_DECODER_RESULT_SUCCESS)
		return 2;
	return out_size == strlen(in) && memcmp(out, in, out_size) == 0 ? 0 : 3;
}
C
			gcc -I"$ROOT/usr/include" brotli-test.c -o brotli-test -L"$ROOT/usr/lib" -lbrotlienc -lbrotlidec
			LD_LIBRARY_PATH="$PWD/$SRC/build" ./brotli-test
		]],
			{ SRC = src }
		)
	elseif sub == "python" then
		python.test_import({ "brotli" })
		sh.run([[
			site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
			PYTHONPATH="$site" python3 -c 'import brotli; d = b"zoi" * 100; assert brotli.decompress(brotli.compress(d)) == d'
		]])
	end
	return true
end
