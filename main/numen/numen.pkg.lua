local version = ZOI.VERSION or "0.10.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the v0.9.0 tag (upstream publishes no tarball of its
-- own and signs nothing). Nobody publishes a hash for it (Terra builds it
-- without one, Vicinae fetches the tag with git): the maintainer computed
-- this sha512 from a one-off download on 2026-12-19, as Zoidberg's
-- guidelines (5.3) require when no trusted source publishes any hash.
local sha512 =
	"d5ec9e704d35c7faf794e601aed7a2a276f2cce5d6ca4f864e15091ecd0da2d613f2f9e7a12c15a836d1b4180b0a8d1a3c726c2365f99268ad8e66ff8d737a11"

-- numen, Vicinae's calculator backend: a dependency-free C++23 library
-- for expressions with units, currencies, dates and time zones (time zones
-- from the system's tzdata through std::chrono). Built as Terra (Fyra Labs'
-- Fedora repository) builds it: a shared library, which @main/kde/vicinae
-- links (USE_SYSTEM_NUMEN). Upstream's CMake project still says 0.8.0 for
-- this release, so the library's soname (one per release, no ABI promise)
-- and the CMake package version are 0.8.0. Left off: the REPL (it fetches
-- replxx with git at configure time). The vendored nlohmann/json (only the
-- REPL uses it) and HowardHinnant/date (macOS only) are deleted. Upstream's
-- tests are built against the system Catch2 and run in test().
--   main: libnumen
--   dev:  the headers, the .so link and the CMake package

metadata({
	name = "numen",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Zero dependency calculator library with units and timezone conversions",
	website = "https://github.com/vicinaehq/numen",
	git = "https://github.com/vicinaehq/numen",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Vicinae contributors",
		website = "https://github.com/vicinaehq",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libnumen.so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "cpp", "library", "calculator", "units" },
	sources = {
		{
			url = "https://github.com/vicinaehq/numen/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "numen-" .. version .. ".tar.gz",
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
					"zoi:@main/catch2",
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
					-- std::chrono's time zone database
					"zoi:@core/tzdata",
				},
			},
			dev = {
				required = {
					"zoi:@main/numen",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/tzdata",
		},
	},
})

local src = "numen-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libnumen.so",
	"usr/lib/cmake",
}

function prepare()
	sh.run(
		[[
		rm -r "$SRC/vendor/nlohmann" "$SRC/vendor/date"
	]],
		{ SRC = src }
	)
end

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBUILD_SHARED_LIBS=ON",
			"-DBUILD_REPL=OFF",
			"-DBUILD_TESTS=ON",
			"-DUSE_SYSTEM_CATCH=ON",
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

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (parser, units, dates, time zones, locales), then
		-- the staged library.
		main = [[
			ctest --test-dir build --output-on-failure -j"$(nproc)"
			lib="$(echo "$ROOT"/usr/lib/libnumen.so.*.*)"
			test -f "$lib"
			readelf -d "$lib" | grep -q 'SONAME.*libnumen\.so\.'
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/numen/numen.hpp"
			test -L "$ROOT/usr/lib/libnumen.so"
			test -f "$ROOT/usr/lib/cmake/numen/numenConfig.cmake"
			test -f "$ROOT/usr/lib/cmake/numen/numenTargets.cmake"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub])
	end
	return true
end
