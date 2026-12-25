local version = ZOI.VERSION or "1.5.0"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The hash matches Gentoo's Manifest. Upstream publishes no signature.
local sha512 =
	"34c9193b804e990b0828a5759e4d7ef1d1859174262d3b305d03e65285edb35c7f429e8071d9dd2c6da0c16e842b40b439bf215704636ae15dd5886151f0d17a"

-- As Rocky Linux's flac, flac-libs and flac-devel.

metadata({
	name = "flac",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Free Lossless Audio Codec",
	website = "https://xiph.org/flac/",
	git = "https://gitlab.xiph.org/xiph/flac",
	-- The libraries are BSD-3-Clause, the flac and metaflac programs
	-- GPL-2.0-or-later.
	license = "BSD-3-Clause AND GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Xiph.Org Foundation",
		website = "https://www.xiph.org/",
	},
	-- main: the flac and metaflac programs
	-- libs: libFLAC and libFLAC++
	-- dev: their headers, .so links, pkg-config files, m4 files and
	-- documentation
	sub_packages = { "main", "libs", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "flac", "metaflac" },
		libs = {},
		dev = {},
	},
	sub_provides = {
		main = {},
		libs = { "libFLAC.so", "libFLAC++.so" },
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
			commands = { "flac" },
			hints = { dnf = "flac", pacman = "flac", apt = "flac" },
		},
		libs = {
			libs = { "libFLAC.so.14", "libFLAC++.so.11" },
			hints = { dnf = "flac-libs", pacman = "flac", apt = "libflac14" },
		},
	},
	tags = {
		"c",
		"library",
		"cli",
		"audio",
		"codec",
		"xiph",
	},
	sources = {
		{
			url = "https://downloads.xiph.org/releases/flac/flac-" .. version .. ".tar.xz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/libogg:dev",
					"zoi:@core/make",
					"zoi:@core/nasm",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/flac:libs",
					"zoi:@core/glibc",
				},
			},
			libs = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/libogg",
				},
			},
			dev = {
				required = {
					"zoi:@core/flac:libs",
					"zoi:@core/libogg:dev",
				},
			},
		},
	},
})

local src = "flac-" .. version

function build()
	once.run("built", function()
		-- Without the Doxygen API documentation, which the build would
		-- otherwise make whenever doxygen happens to be installed.
		autotools.configure(src, { "--disable-static", "--disable-doxygen-docs" })
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, then each sub-package keeps its files (as Rocky
	-- Linux's %files lists them); no libtool archives.
	autotools.install(src)
	files.remove({ "usr/lib/*.la" })
	if sub == "main" then
		files.keep({ "usr/bin", "usr/share/man/man1" })
	elseif sub == "libs" then
		files.keep({ "usr/lib/libFLAC*.so.*" })
	elseif sub == "dev" then
		files.remove({ "usr/bin", "usr/share/man/man1", "usr/lib/libFLAC*.so.*" })
	end

	zlicense(src .. "/COPYING.Xiph")
	zlicense(src .. "/COPYING.GPL")
end

function test(args)
	local sub = (args and args.sub) or "main"
	-- Upstream's test suite takes an hour at its default level; as
	-- Arch Linux, its quick level runs (the Makefile sets the level in
	-- its command, so it is edited), once, with the libraries. Its output
	-- goes to a file: it prints bytes that are not UTF-8, which Zoi stops at.
	-- As root (Zoidberg's CI), a file without write permission is writable
	-- all the same, which two tests take for an error: there they open that
	-- file read-only.
	if sub == "libs" then
		sh.run([[
			sed -i 's/FLAC__TEST_LEVEL=1/FLAC__TEST_LEVEL=0/' "$SRC/test/Makefile"
			if [ "$(id -u)" = 0 ]; then
				for f in "$SRC/src/test_libFLAC/metadata_manip.c" "$SRC/src/test_libFLAC++/metadata_manip.cpp"; do
					sed -i '/simple iterator on read-only file/,/is writable/ s|/\*read_only=\*/false|/*read_only=*/true|' "$f"
				done
			fi
			make -C "$SRC" check > flac-check.log 2>&1 || {
				tail -n 150 flac-check.log | LC_ALL=C tr -cd '\11\12\40-\176' >&2
				exit 1
			}
		]], { SRC = src })
	end
	local checks = {
		main = [[
			# libFLAC is in flac:libs: the one just built.
			LD_LIBRARY_PATH="$PWD/$SRC/src/libFLAC/.libs" "$ROOT/usr/bin/flac" --version | grep -F "$VER"
		]],
		dev = [[
			test -f "$ROOT/usr/include/FLAC/stream_decoder.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" flac flac++
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
