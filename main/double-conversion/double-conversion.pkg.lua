local version = ZOI.VERSION or "3.4.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag; the hash matches Fedora's sources
-- file (SHA512). Arch Linux builds the same tag from git. Upstream signs
-- nothing.
local sha512 =
	"9a6f43497a772c78660d0c0f9bc42902f5cb99066a08f0ab50345db37ddf62bb491ae7f5ca45819251e3a1d41282e5646b269e912cbd24eca6b440a31409712f"

-- As Arch Linux builds it (a shared library), with upstream's tests.
-- Qt 6 (QtCore) formats and parses floating-point numbers with it.
--   main: libdouble-conversion
--   dev:  the headers, .so link, pkg-config and CMake files

metadata({
	name = "double-conversion",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Binary-decimal and decimal-binary routines for IEEE doubles",
	website = "https://github.com/google/double-conversion",
	git = "https://github.com/google/double-conversion",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Google and the V8 project authors",
		website = "https://github.com/google/double-conversion",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libdouble-conversion.so" },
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
			libs = { "libdouble-conversion.so.3" },
			hints = { dnf = "double-conversion", pacman = "double-conversion", apt = "libdouble-conversion3" },
		},
	},
	tags = { "c++", "library", "math", "floating-point" },
	sources = {
		{
			url = "https://github.com/google/double-conversion/archive/v"
				.. version
				.. "/double-conversion-"
				.. version
				.. ".tar.gz",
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
					"zoi:@core/pkgconf",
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
					"zoi:@main/double-conversion",
				},
			},
		},
	},
})

local src = "double-conversion-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libdouble-conversion.so",
	"usr/lib/pkgconfig",
	"usr/lib/cmake",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", { "-DBUILD_SHARED_LIBS=ON", "-DBUILD_TESTING=ON" })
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

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests, then the staged library.
		main = [[
			ctest --test-dir build --output-on-failure -j"$(nproc)"
			test -e "$ROOT/usr/lib/libdouble-conversion.so.3"
			nm -D "$ROOT/usr/lib/libdouble-conversion.so.3" | grep -q 'DoubleToStringConverter'
		]],
		dev = [[
			test -f "$ROOT/usr/include/double-conversion/double-conversion.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion double-conversion)" = "$VER"
			test -f "$ROOT/usr/lib/cmake/double-conversion/double-conversionConfig.cmake"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
