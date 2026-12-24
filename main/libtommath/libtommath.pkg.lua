local version = ZOI.VERSION or "1.3.0"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Gentoo's Manifest. Arch
-- Linux builds the same release from the git tag. Upstream signs it, but
-- the key (Steffen Jaeckel's, C4386A237ED43A475541B9427B2CD0DD4BCFF59B) is
-- bound only with SHA-1, which Zoi rejects: pinned by hash.
local sha512 =
	"6e90ba918d2589525b6b2247edb50f1b90b228854ffc817686d27e0bdc4c0ffbb861d67d90ce5f61e2601a426d6d7cb0ee35e68b5e17695eb06ea734d4fe5fe5"

-- As Arch Linux builds it: the shared library with upstream's
-- makefile.shared (through libtool), IGNORE_SPEED so it takes the build
-- flags of the environment. Upstream's test program runs against it.
-- Firebird's client library (@main/libfbclient) and libtomcrypt use it.
--   main: libtommath.so.1
--   dev:  tommath.h, the .so link and the pkg-config file

metadata({
	name = "libtommath",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Portable number theoretic multiple-precision integer library",
	website = "https://www.libtom.net/LibTomMath/",
	git = "https://github.com/libtom/libtommath",
	license = "Unlicense",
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
		main = { "libtommath.so" },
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
			libs = { "libtommath.so.1" },
			hints = { dnf = "libtommath", pacman = "libtommath", apt = "libtommath1" },
		},
	},
	tags = { "c", "library", "math", "bignum" },
	sources = {
		{
			url = "https://github.com/libtom/libtommath/releases/download/v"
				.. version
				.. "/ltm-"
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
					"zoi:@core/libtool",
					"zoi:@core/make",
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
					"zoi:@main/libtommath",
				},
			},
		},
	},
})

local src = "libtommath-" .. version
local dev_files = { "usr/include", "usr/lib/libtommath.so", "usr/lib/pkgconfig" }

function build()
	once.run("built", function()
		sh.run([[make -C "$SRC" -f makefile.shared -j"$(nproc)" IGNORE_SPEED=1]], { SRC = src })
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	sh.run(
		[[make -C "$SRC" -f makefile.shared PREFIX=/usr DESTDIR="$ROOT" INSTALL_GROUP=root install]],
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
		-- Upstream's test program (built against the static objects, as
		-- Gentoo runs it), then the staged library.
		main = [[
			make -C "$SRC" -j"$(nproc)" IGNORE_SPEED=1 test
			(cd "$SRC" && ./test)
			test -e "$ROOT/usr/lib/libtommath.so.1"
			nm -D "$ROOT/usr/lib/libtommath.so.1" | grep -q ' T mp_init$'
		]],
		dev = [[
			test -f "$ROOT/usr/include/tommath.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libtommath)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
