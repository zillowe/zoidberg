local version = ZOI.VERSION or "0.9.6.1"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's tag archive; the hash matches Fedora's sources file and Alpine
-- Linux's APKBUILD (SHA512). Upstream does not sign releases.
local sha512 =
	"d8db4eb22c33bf2e2a4a092318c01be61ec16fc0d0f9d0d7218d1ab5e17600515ecb02a19a38334f255b4928477a88cd07bbd1ae18844091ea68bf645f3bda49"

-- libQuotient, the Qt library for Matrix clients (end-to-end encryption
-- through @main/libolm, secrets in the keyring through QtKeychain), as Arch
-- Linux builds it (Qt 6, shared library), with upstream's tests (Arch Linux
-- builds without them). NeoChat uses it.
--   main: the library and quotest (upstream's end-to-end test client, as
--         Arch Linux ships it)
--   dev:  headers, the .so link, the pkg-config file and the CMake package

metadata({
	name = "libquotient",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A Qt library to write cross-platform clients for Matrix",
	website = "https://quotient-im.github.io/libQuotient/",
	git = "https://github.com/quotient-im/libQuotient",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Quotient project",
		website = "https://quotient-im.github.io/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "quotest" },
		dev = {},
	},
	sub_provides = {
		main = { "libQuotientQt6.so" },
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
			libs = { "libQuotientQt6.so.0.9" },
			hints = { dnf = "libquotient-qt6", pacman = "libquotient" },
		},
	},
	tags = { "qt6", "library", "matrix", "chat" },
	sources = {
		{
			url = "https://github.com/quotient-im/libQuotient/archive/refs/tags/" .. version .. ".tar.gz",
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
					"zoi:@core/openssl",
					"zoi:@core/pkgconf",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qtkeychain-qt6:dev",
					"zoi:@main/libolm:dev",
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
					"zoi:@core/openssl",
					"zoi:@main/kde/qt6-base",
					"zoi:@main/kde/qtkeychain-qt6",
					"zoi:@main/libolm",
				},
			},
			dev = {
				required = {
					"zoi:@core/openssl",
					"zoi:@main/kde/libquotient",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qtkeychain-qt6:dev",
					"zoi:@main/libolm:dev",
				},
			},
		},
	},
})

local src = "libQuotient-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/pkgconfig",
	"usr/lib/libQuotientQt6.so",
	"usr/share/ndk-modules",
}

function build()
	once.run("built", function()
		-- Two tests look for their data beside __FILE__, which the build's
		-- prefix map turns into a path that does not exist.
		sh.run(
			[[
			cd "$SRC/autotests"
			sed -i 's/fromUtf8(__FILE__)/fromUtf8(DATA_DIR)/' testcrosssigning.cpp testkeyimport.cpp
			grep -q 'fromUtf8(DATA_DIR)' testcrosssigning.cpp
			grep -q 'fromUtf8(DATA_DIR)' testkeyimport.cpp
		]],
			{ SRC = src }
		)
		cmake.configure(src, "build", {
			-- As Arch Linux.
			"-DBUILD_SHARED_LIBS=ON",
			"-DBUILD_TESTING=ON",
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

	zlicense(src .. "/LICENSES/LGPL-2.1-or-later.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's unit tests but testolmaccount, which needs a
		-- homeserver as quotest does (so Alpine Linux too), on Qt's
		-- offscreen platform with a private home.
		main = [[
			rm -rf test-home && mkdir -p test-home/run && chmod 0700 test-home/run
			HOME="$PWD/test-home" XDG_RUNTIME_DIR="$PWD/test-home/run" QT_QPA_PLATFORM=offscreen \
				ctest --test-dir build --output-on-failure -E '^testolmaccount$'
			test -e "$ROOT/usr/lib/libQuotientQt6.so.0.9"
			readelf -d "$ROOT/usr/lib/libQuotientQt6.so.0.9" | grep -q 'libolm\.so\.3'
			readelf -d "$ROOT/usr/lib/libQuotientQt6.so.0.9" | grep -q 'libqt6keychain'
			test -x "$ROOT/usr/bin/quotest"
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/Quotient/connection.h"
			test -L "$ROOT/usr/lib/libQuotientQt6.so"
			test -f "$ROOT/usr/lib/cmake/QuotientQt6/QuotientQt6Config.cmake"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
