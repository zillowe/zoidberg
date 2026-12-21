local version = ZOI.VERSION or "5.1.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball. No distribution publishes a SHA512 for it
-- (Fedora lists an MD5), so the hash is Arch Linux's sha256sums. Upstream
-- does not sign releases.
local sha256 = "6749259e89bbb273f3f5ad7acdffb7c47a2cf8fcaeab4c4695484cef5f4c6b46"

-- libmusicbrainz 5, the MusicBrainz web service client library that
-- @main/kde/libkcddb looks discs up with, as Arch Linux builds it, with
-- Arch's patches (patches/, upstream pull requests 5, 16 and 19: the
-- web service's new fields, libxml2 2.12 and later, and C++ fixes; the
-- copies match Arch Linux's sha256sums). The Doxygen API documentation
-- stays off. Upstream's tests query musicbrainz.org; test() checks the
-- staged library instead.
--   main: the library
--   dev:  headers, the .so link and the pkg-config file

metadata({
	name = "libmusicbrainz5",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library That Provides Access to the MusicBrainz Server",
	website = "https://musicbrainz.org/doc/libmusicbrainz",
	git = "https://github.com/metabrainz/libmusicbrainz",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The MetaBrainz Foundation",
		website = "https://musicbrainz.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libmusicbrainz5.so" },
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
			libs = { "libmusicbrainz5.so.1" },
			hints = { dnf = "libmusicbrainz5", pacman = "libmusicbrainz5", apt = "libmusicbrainz5cc2v5" },
		},
	},
	tags = { "c++", "library", "music", "metadata" },
	sources = {
		{
			url = "https://github.com/metabrainz/libmusicbrainz/releases/download/release-"
				.. version
				.. "/libmusicbrainz-"
				.. version
				.. ".tar.gz",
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
					"zoi:@core/libxml2",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@main/neon:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/libxml2",
					"zoi:@main/neon",
				},
			},
			dev = {
				required = {
					"zoi:@core/libxml2",
					"zoi:@main/libmusicbrainz5",
					"zoi:@main/neon:dev",
				},
			},
		},
	},
})

local src = "libmusicbrainz-" .. version
local patches = {
	"libmusicbrainz5-5.patch",
	"libmusicbrainz5-16.patch",
	"libmusicbrainz5-19.patch",
}
local dev_files = {
	"usr/include",
	"usr/lib/pkgconfig",
	"usr/lib/libmusicbrainz5.so",
}

function prepare()
	once.run("prepared", function()
		for _, p in ipairs(patches) do
			sh.run([[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/$P"]], { SRC = src, P = p })
		end
	end)
end

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			-- As Arch Linux: upstream's CMakeLists predates CMake 3.5.
			"-DCMAKE_POLICY_VERSION_MINIMUM=3.5",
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

	zlicense(src .. "/COPYING.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			test -e "$ROOT/usr/lib/libmusicbrainz5.so.1"
			readelf -d "$ROOT/usr/lib/libmusicbrainz5.so.1" | grep -q 'libneon'
			nm -D "$ROOT/usr/lib/libmusicbrainz5.so.1" | grep -q ' T mb5_query_new'
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/musicbrainz5/Query.h"
			test -L "$ROOT/usr/lib/libmusicbrainz5.so"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libmusicbrainz5)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
