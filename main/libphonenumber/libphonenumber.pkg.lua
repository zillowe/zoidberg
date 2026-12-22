local version = ZOI.VERSION or "9.0.45"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the v9.0.45 tag; the hash matches Alpine Linux's
-- APKBUILD (sha512). Upstream does not sign it. (Arch Linux builds the
-- v9.0.46 tag from git; no distribution publishes a hash for that archive
-- yet.)
local sha512 =
	"dde9511ac9b689655c5c3ec313e9f095ec7005e6d3a0d6ac4fdb4abf3054b83bed42487afd77420fd54174e70ff568855149e02813a194eefd872cd06f3b2b04"

-- Google's phone number parsing, formatting and validation library (C++),
-- for evolution-data-server's contact matching and KDE's address books,
-- built as Arch Linux's libphonenumber with CMake: shared libraries only,
-- ICU regular expressions, std::mutex instead of Boost, the offline
-- geocoder, on the system protobuf and Abseil. Patches (patches/): Arch
-- Linux's two (protobuf through its CMake package; the tests with shared
-- libraries only) and Alpine Linux's for Abseil 2026's MutexLock.
-- Difference from Arch Linux: the metadata is not regenerated
-- (-DREGENERATE_METADATA=OFF, as Alpine): the generated metadata in the
-- source tree is used. Regenerating it runs upstream's prebuilt
-- tools/java/cpp-build/target/cpp-build-1.0-SNAPSHOT-jar-with-dependencies.jar,
-- which is committed to the source tree (a prebuilt binary, which main
-- does not run); building that jar needs Maven, which is not packaged.
-- Upstream's tests (GoogleTest) run in test() as Arch runs them.
-- Split into main (libphonenumber and libgeocoding) and dev (headers, .so
-- links and CMake files).

metadata({
	name = "libphonenumber",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Google's library for parsing, formatting and validating international phone numbers",
	website = "https://github.com/google/libphonenumber",
	git = "https://github.com/google/libphonenumber",
	license = "Apache-2.0 AND BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Google LLC and the libphonenumber contributors",
		website = "https://github.com/google/libphonenumber",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libgeocoding.so", "libphonenumber.so" },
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
			hints = { dnf = "libphonenumber", pacman = "libphonenumber", apt = "libphonenumber8" },
		},
	},
	tags = { "c++", "library", "phone", "i18n" },
	sources = {
		{
			url = "https://github.com/google/libphonenumber/archive/v" .. version .. ".tar.gz",
			name = "libphonenumber-v" .. version .. ".tar.gz",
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
					"zoi:@core/gtest:dev",
					"zoi:@core/icu",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@main/abseil-cpp:dev",
					"zoi:@main/protobuf",
					"zoi:@main/protobuf:dev",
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
					"zoi:@core/icu",
					"zoi:@main/abseil-cpp",
					"zoi:@main/protobuf",
				},
			},
			dev = {
				required = {
					"zoi:@core/icu",
					"zoi:@main/libphonenumber",
					"zoi:@main/protobuf:dev",
				},
			},
		},
	},
})

local src = "libphonenumber-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libgeocoding.so",
	"usr/lib/libphonenumber.so",
}

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			for p in 0001-Use-find_package-for-protobuf.patch 0002-Fix-BUILD_STATIC_LIB-OFF.patch \
				0003-absl-cpp-2026.patch; do
				patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/$p"
			done
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		sh.run(
			[[
			cmake -S "$SRC/cpp" -B build -G Ninja \
				-DCMAKE_INSTALL_PREFIX=/usr -DCMAKE_INSTALL_LIBDIR=lib -DCMAKE_BUILD_TYPE=None \
				-DCMAKE_CXX_STANDARD=17 \
				-DBUILD_STATIC_LIB=OFF \
				-DREGENERATE_METADATA=OFF \
				-DUSE_BOOST=OFF \
				-DUSE_STDMUTEX=ON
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
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/LICENSE")
	zlicense(src .. "/LICENSE.Chromium")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests, as Arch Linux runs them (the tests target builds
		-- and runs them); then the staged libraries.
		main = [[
			cmake --build build --target tests
			ls "$ROOT"/usr/lib/libphonenumber.so.* "$ROOT"/usr/lib/libgeocoding.so.* >/dev/null
		]],
		dev = [[
			test -f "$ROOT/usr/include/phonenumbers/phonenumberutil.h"
			ls "$ROOT"/usr/lib/cmake/libphonenumber/*.cmake >/dev/null
		]],
	}
	sh.run(checks[sub], { SRC = src })
	return true
end
