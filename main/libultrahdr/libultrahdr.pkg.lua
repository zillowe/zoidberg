local version = ZOI.VERSION or "2.0.2"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the tag; the hash matches Homebrew's libultrahdr
-- formula and FreeBSD's ports distinfo (SHA256). Arch Linux builds the git
-- tag. Upstream signs nothing.
local sha256 = "aa8d193bb887c348c419780511dd03b374f4e07af8812b6d3f80c8537cf1ef2c"

-- libultrahdr, Google's reference codec for Ultra HDR (JPEG with a gain
-- map), as Arch Linux builds it: shared, the system libjpeg-turbo, the
-- ultrahdr_app tool, and upstream's tests against the system GoogleTest
-- (Arch's patch, patches/, instead of the download). ImageMagick reads and
-- writes Ultra HDR with it.
--   main: libuhdr.so.2 and ultrahdr_app
--   dev:  the header, .so link and pkg-config file

metadata({
	name = "libultrahdr",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "The reference codec for the Ultra HDR format",
	website = "https://github.com/google/libultrahdr",
	git = "https://github.com/google/libultrahdr",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Google LLC",
		website = "https://github.com/google/libultrahdr",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "ultrahdr_app" },
		dev = {},
	},
	sub_provides = {
		main = { "libuhdr.so" },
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
			libs = { "libuhdr.so.2" },
			hints = { pacman = "libultrahdr" },
		},
	},
	tags = { "c++", "library", "image", "hdr", "jpeg" },
	sources = {
		{
			url = "https://github.com/google/libultrahdr/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "libultrahdr-" .. version .. ".tar.gz",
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
					"zoi:@core/gtest:dev",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/ninja",
					"zoi:@core/patch",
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
					"zoi:@core/libjpeg-turbo",
				},
			},
			dev = {
				required = {
					"zoi:@main/libultrahdr",
				},
			},
		},
	},
})

local src = "libultrahdr-" .. version
local dev_files = { "usr/include", "usr/lib/libuhdr.so", "usr/lib/pkgconfig" }

function prepare()
	once.run("prepared", function()
		sh.run([[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/unbundle-gtest.patch"]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DUHDR_BUILD_TESTS=ON",
			"-Wno-author",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	sh.run([[rm -f "$ROOT"/usr/lib/*.a]])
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
		-- Upstream's tests (as Arch Linux's check()), then the staged
		-- library's soname and API.
		main = [[
			ctest --test-dir build --output-on-failure
			readelf -d "$ROOT/usr/lib/libuhdr.so.2" | grep -q 'SONAME.*libuhdr.so.2'
			readelf -Ws --dyn-syms "$ROOT/usr/lib/libuhdr.so.2" | grep -q ' uhdr_create_encoder$'
			test -x "$ROOT/usr/bin/ultrahdr_app"
		]],
		dev = [[
			test -f "$ROOT/usr/include/ultrahdr_api.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libuhdr
		]],
	}
	if checks[sub] then
		sh.run(checks[sub])
	end
	return true
end
