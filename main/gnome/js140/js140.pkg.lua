local version = ZOI.VERSION or "140.17.0"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- SpiderMonkey is released inside Firefox ESR's source tarball. The hash
-- is Mozilla's SHA512SUMS file for the release (Arch Linux pins the same
-- file by sha256, 4d6ed3b1...), and the tarball is checked against its
-- signature by Mozilla's release key (listed as valid by Arch Linux; the
-- committed key is keys.openpgp.org's copy).
local sha512 =
	"c569f4f1ecbadec4c24ab60af6c8ff03f6c1292e7b2446edca7cc6f5575bd8d98e3ee9efb9877eba98bdb15354a4c4260515f8c6fd9aa9d198b26722f60ae5f4"
local signing_keys = {
	"14F26682D0916CDD81E37B6D61B7B526D98F0353", -- Mozilla Software Releases
}
local major = version:match("^(%d+)")

-- SpiderMonkey 140, Mozilla's JavaScript engine, as GNOME's GJS uses it
-- (Arch Linux's js140): the shared libmozjs-140 with the Intl API on its
-- bundled ICU (as Arch Linux: SpiderMonkey needs a newer ICU than many
-- systems have, and its data tables), the system zlib, readline in the js
-- shell, Rust SIMD, cross-language LTO between Clang and Rust (Rust uses
-- the same system LLVM), and Arch Linux's patches (patches/: XP_UNIX in
-- js-config.h, and the build system's fixes for Python 3.14).
-- Differences from Arch Linux:
--   * No PGO: Arch Linux builds with profile data it generates separately
--     (js140-pgo-data), which needs a profiling run; Zoidberg's builds
--     have no profile. LTO stays on.
--   * mach does not install Python native packages from PyPI
--     (MACH_BUILD_PYTHON_NATIVE_PACKAGE_SOURCE=none instead of pip): the
--     build has none it needs, and fetching from PyPI would be unpinned.
--   * The headers, pkg-config file and js140-config are in the dev
--     sub-package.
-- Sub-packages:
--   main: libmozjs-140.so (unversioned, as upstream names it) and the js140
--         shell
--   dev:  the headers, mozjs-140.pc and js140-config

metadata({
	name = "js140",
	repo = "main/gnome",
	version = version,
	revision = "2",
	-- No link-time optimisation, as Arch Linux (options=(!lto)).
	build_flags = {
		cflags = { remove = { "-flto=auto", "-ffat-lto-objects" } },
		ldflags = { remove = { "-flto=auto" } },
	},
	debug = { sub_package = true },
	description = "JavaScript interpreter and libraries - Version 140",
	website = "https://spidermonkey.dev/",
	git = "https://github.com/mozilla-firefox/firefox",
	license = "MPL-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Mozilla Foundation",
		website = "https://www.mozilla.org",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "js" .. major },
		dev = { "js" .. major .. "-config" },
	},
	sub_provides = {
		main = { "libmozjs-" .. major .. ".so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	ci = {
		-- A large C++ and Rust build with cross-language LTO.
		tags = {
			["linux-amd64"] = "saas-linux-2xlarge-amd64",
			linux = "saas-linux-2xlarge-amd64",
		},
		timeout = "5h",
	},
	types = { "source" },
	quiet = { "build" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libmozjs-" .. major .. ".so" },
			hints = { dnf = "mozjs" .. major, pacman = "js" .. major, apt = "libmozjs-" .. major .. "-0" },
		},
	},
	tags = { "c++", "rust", "library", "javascript", "interpreter", "gnome" },
	sources = {
		{
			url = "https://archive.mozilla.org/pub/firefox/releases/"
				.. version
				.. "esr/source/firefox-"
				.. version
				.. "esr.source.tar.xz",
			sha512 = sha512,
			sig = ".asc",
			keys = signing_keys,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/llvm",
					"zoi:@core/llvm:clang",
					"zoi:@core/llvm:lld",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/readline",
					"zoi:@core/rust",
					"zoi:@core/zlib",
					"zoi:@main/rust/cbindgen",
					"zoi:@main/zip",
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
					"zoi:@core/readline",
					"zoi:@core/zlib",
				},
			},
			dev = {
				required = {
					"zoi:@main/gnome/js140",
					-- js140-config
					"zoi:@core/bash",
				},
			},
		},
	},
})

local src = "firefox-" .. version

function prepare()
	once.run("prepared", function()
		-- Arch Linux's patches and .mozconfig, without its PGO lines. The
		-- object directory is relative to the source: build() runs in
		-- another directory than prepare().
		sh.run(
			[[
			cd "$SRC"
			for p in "$PKGLUADIR"/patches/*.patch; do
				patch -Np1 -i "$p"
			done
			mkdir -p ../mozbuild
			cat > .mozconfig <<END
ac_add_options --enable-application=js
mk_add_options MOZ_OBJDIR=@TOPSRCDIR@/obj

ac_add_options --prefix=/usr
ac_add_options --enable-release
ac_add_options --enable-hardening
ac_add_options --enable-optimize
ac_add_options --enable-rust-simd
ac_add_options --enable-linker=lld
ac_add_options --disable-bootstrap
ac_add_options --disable-debug
ac_add_options --disable-jemalloc
ac_add_options --disable-strip

# System libraries
ac_add_options --with-system-zlib
ac_add_options --without-system-icu

# Features
ac_add_options --enable-readline
ac_add_options --enable-shared-js
ac_add_options --enable-tests
ac_add_options --with-intl-api

# LTO (Arch Linux also uses its PGO profile here)
ac_add_options --enable-lto=cross
END
		]],
			{ SRC = src }
		)
	end)
end

-- The environment of every mach step.
local mach_env = [[
export CC=clang CXX=clang++
export MACH_BUILD_PYTHON_NATIVE_PACKAGE_SOURCE=none
export MOZBUILD_STATE_PATH="$PWD/mozbuild"
export MOZ_BUILD_DATE="$(date -u${SOURCE_DATE_EPOCH:+d @$SOURCE_DATE_EPOCH} +%Y%m%d%H%M%S)"
export MOZ_NOSPAM=1
]]

function build()
	once.run("built", function()
		-- malloc_usable_size is used across the code base, so
		-- _FORTIFY_SOURCE=2, as Arch Linux.
		sh.run(
			mach_env .. [[
			CFLAGS="${CFLAGS:-}"; CXXFLAGS="${CXXFLAGS:-}"
			export CFLAGS="${CFLAGS/_FORTIFY_SOURCE=3/_FORTIFY_SOURCE=2}"
			export CXXFLAGS="${CXXFLAGS/_FORTIFY_SOURCE=3/_FORTIFY_SOURCE=2}"
			cd "$SRC"
			./mach build --priority normal
		]],
			{ SRC = src }
		)
	end)
end

local dev_files = {
	"usr/bin/js" .. major .. "-config",
	"usr/include",
	"usr/lib/pkgconfig",
}

function package(args)
	local sub = (args and args.sub) or "main"

	-- As Arch Linux: the static library (.ajs) is not installed, and the
	-- headers and pkg-config file lose their executable bits.
	sh.run(
		[[
		make -C "$SRC/obj" DESTDIR="$ROOT" install
		rm "$ROOT"/usr/lib/*.ajs
		find "$ROOT"/usr/lib/pkgconfig "$ROOT"/usr/include -type f -exec chmod a-x {} +
	]],
		{ SRC = src }
	)
	if sub == "main" then
		files.remove(dev_files)
	else
		files.keep(dev_files)
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's basic JIT tests (part of Arch Linux's check(), which
		-- also runs the whole jstests suite), then the staged shell.
		main = [[
			cd "$SRC"
			python3 js/src/jit-test/jit_test.py --no-progress -j"$(nproc)" --timeout 300 obj/dist/bin/js basic
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			test "$("$ROOT/usr/bin/js$MAJOR" -e 'print(new Intl.NumberFormat("de-DE").format(1234.5))')" = "1.234,5"
			test "$("$ROOT/usr/bin/js$MAJOR" -e 'print([3, 1, 2].toSorted().join(""))')" = 123
			readelf -d "$ROOT/usr/lib/libmozjs-$MAJOR.so" | grep -q 'SONAME.*libmozjs-'"$MAJOR"'.so'
		]],
		dev = [[
			test -f "$ROOT/usr/include/mozjs-$MAJOR/jsapi.h"
			grep -q 'XP_UNIX' "$ROOT/usr/include/mozjs-$MAJOR/js-config.h"
			pc="$ROOT/usr/lib/pkgconfig/mozjs-$MAJOR.pc"
			test "$(pkg-config --modversion "$pc")" = "$VER"
			test "$(sh "$ROOT/usr/bin/js$MAJOR-config" --version)" = "$VER"
		]],
	}
	sh.run(checks[sub], { SRC = src, MAJOR = major, VER = version })
	return true
end
