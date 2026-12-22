local version = ZOI.VERSION or "1.0.3"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (.tar.xz, the smallest); the hash matches
-- Arch Linux's sha256sums. Arch Linux lists no signing key.
local sha256 = "a327e438e238d6c9093f1845acc44dec20d4264639a3de1f3caf0927bd852e3b"

-- A strictly RFC 3986 compliant URI parsing library, built as Arch Linux
-- builds it: the shared library (char and wchar_t interfaces) and the
-- uriparse command; no API reference (it needs Doxygen, Graphviz and Qt's
-- qhelpgenerator) and no test suite (as Arch: test() checks the staged
-- library instead).
--   main: the library and uriparse
--   dev:  headers, .so link, CMake and pkg-config files

metadata({
	name = "uriparser",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Strictly RFC 3986 compliant URI parsing and handling library",
	website = "https://uriparser.github.io/",
	git = "https://github.com/uriparser/uriparser",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Weijia Song, Sebastian Pipping and the uriparser contributors",
		website = "https://uriparser.github.io/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "uriparse" },
		dev = {},
	},
	sub_provides = {
		main = { "liburiparser.so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	sub_compat = {
		main = {
			libs = { "liburiparser.so.1" },
			hints = { dnf = "uriparser", pacman = "uriparser", apt = "liburiparser1" },
		},
	},
	tags = { "c", "library", "uri", "url", "parser" },
	sources = {
		{
			url = "https://github.com/uriparser/uriparser/releases/download/uriparser-"
				.. version
				.. "/uriparser-"
				.. version
				.. ".tar.xz",
			sha256 = sha256,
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
					"zoi:@core/pkgconf",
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
					"zoi:@main/uriparser",
				},
			},
		},
	},
})

local src = "uriparser-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/liburiparser.so",
	"usr/lib/cmake",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DCMAKE_BUILD_TYPE=Release",
			"-DURIPARSER_BUILD_DOCS=OFF",
			"-DURIPARSER_BUILD_TESTS=OFF",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		files.remove(dev_files)
	else
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING.BSD-3-Clause")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- uriparse splits a URI into its parts with the staged library.
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			test -e "$ROOT/usr/lib/liburiparser.so.1"
			out="$("$ROOT/usr/bin/uriparse" 'https://user@example.org:8080/a/b?q=1#f')"
			printf '%s\n' "$out" | grep -q 'example\.org'
			printf '%s\n' "$out" | grep -q '8080'
		]],
		dev = [[
			test -f "$ROOT/usr/include/uriparser/Uri.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion liburiparser)" = "$VER"
			test -f "$ROOT/usr/lib/cmake/uriparser-$VER/uriparser-config.cmake"
		]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
