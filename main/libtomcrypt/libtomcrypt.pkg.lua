local version = ZOI.VERSION or "1.18.2"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (crypt-<version>.tar.xz); the hash matches
-- Gentoo's Manifest. Arch Linux checks the signature, but the key (Steffen
-- Jaeckel's, C4386A237ED43A475541B9427B2CD0DD4BCFF59B) is bound only with
-- SHA-1, which Zoi rejects: pinned by hash.
local sha512 =
	"f6117a12a42b07f8de4a8aedbccf6ff4ee94b4b81cb7263af99627c32eae646ca8ead7d3063737918db4aa118673001fcf2cfa8e4ca8b528fb00045fda7cc893"

-- As Arch Linux builds it: the shared library with upstream's
-- makefile.shared (through libtool), with both math back ends (libtommath
-- and GMP; the test program uses libtommath), IGNORE_SPEED so it takes
-- the build flags of the environment. Upstream's test program runs, as
-- Arch Linux runs it. Firebird (@main/libfbclient) builds against it.
--   main: libtomcrypt.so.1
--   dev:  the headers, the .so link and the pkg-config file

metadata({
	name = "libtomcrypt",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Fairly comprehensive, modular and portable cryptographic toolkit",
	website = "https://www.libtom.net/LibTomCrypt/",
	git = "https://github.com/libtom/libtomcrypt",
	license = "WTFPL OR LicenseRef-Public-Domain",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Tom St Denis and the LibTom contributors",
		website = "https://www.libtom.net/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libtomcrypt.so" },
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
			libs = { "libtomcrypt.so.1" },
			hints = { dnf = "libtomcrypt", pacman = "libtomcrypt", apt = "libtomcrypt1" },
		},
	},
	tags = { "c", "library", "crypto" },
	sources = {
		{
			url = "https://github.com/libtom/libtomcrypt/releases/download/v"
				.. version
				.. "/crypt-"
				.. version
				.. ".tar.xz",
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
					"zoi:@core/gmp",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@main/libtommath:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/gmp",
					"zoi:@main/libtommath",
				},
			},
			dev = {
				required = {
					"zoi:@main/libtomcrypt",
					"zoi:@main/libtommath:dev",
				},
			},
		},
	},
})

local src = "libtomcrypt-" .. version
local dev_files = { "usr/include", "usr/lib/libtomcrypt.so", "usr/lib/pkgconfig" }

function build()
	once.run("built", function()
		sh.run(
			[[
			export CFLAGS="$CFLAGS -DLTM_DESC -DGMP_DESC -DUSE_LTM"
			export EXTRALIBS="-ltommath -lgmp"
			make -C "$SRC" -f makefile.shared -j"$(nproc)" IGNORE_SPEED=1 library test
		]],
			{ SRC = src }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	sh.run(
		[[make -C "$SRC" -f makefile.shared DESTDIR="$ROOT" PREFIX=/usr INSTALL_GROUP=root INSTALL_OPTS="" install]],
		{ SRC = src }
	)
	files.remove({ "usr/lib/*.la" })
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
		-- Upstream's test program (built with the library, as Arch Linux
		-- runs it), then the staged library and its math back ends.
		main = [[
			(cd "$SRC" && ./test)
			lib="$ROOT/usr/lib/libtomcrypt.so.1"
			test -e "$lib"
			nm -D "$lib" | grep -Eq ' [DR] ltm_desc$'
			nm -D "$lib" | grep -Eq ' [DR] gmp_desc$'
			readelf -d "$lib" | grep -q 'libtommath'
		]],
		dev = [[
			test -f "$ROOT/usr/include/tomcrypt.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libtomcrypt)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
