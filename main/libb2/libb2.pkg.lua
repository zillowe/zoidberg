local version = ZOI.VERSION or "0.98.1"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag; the hash matches Fedora's sources
-- file (SHA512). Arch Linux builds the same tag from git. Upstream signs
-- nothing.
local sha512 =
	"10478ecccec3472c23e6a73266e7940d81f35f75bb7cb4cfb171b0e40d989aca97881f26601d0e29bd47db6ace7080d77eb7c497739fbfac2dbbf82616a1e65a"
local x86 = SYSTEM.ARCH == "amd64"

-- As Arch Linux builds it: shared only, no -march=native, and on x86-64 the
-- "fat" library that picks the SSE2/SSSE3/SSE4.1/AVX/XOP code at run time
-- (elsewhere the portable C code only). Qt 6 (QtCore's
-- QCryptographicHash) uses it for BLAKE2.
--   main: libb2
--   dev:  blake2.h, the .so link and the pkg-config file

metadata({
	name = "libb2",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "C library providing BLAKE2b, BLAKE2s, BLAKE2bp, BLAKE2sp",
	website = "https://blake2.net/",
	git = "https://github.com/BLAKE2/libb2",
	license = "CC0-1.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Samuel Neves and the BLAKE2 authors",
		website = "https://blake2.net/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libb2.so" },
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
			libs = { "libb2.so.1" },
			hints = { dnf = "libb2", pacman = "libb2", apt = "libb2-1" },
		},
	},
	tags = { "c", "library", "crypto", "hash", "blake2" },
	sources = {
		{
			url = "https://github.com/BLAKE2/libb2/archive/v" .. version .. "/libb2-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/gcc",
					"zoi:@core/libtool",
					"zoi:@core/make",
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
					"zoi:@core/gcc:libgomp",
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@main/libb2",
				},
			},
		},
	},
})

local src = "libb2-" .. version
local dev_files = { "usr/include", "usr/lib/libb2.so", "usr/lib/pkgconfig" }

function prepare()
	once.run("prepared", function()
		sh.run([[cd "$SRC" && autoreconf -vi]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--disable-static",
			"--enable-shared",
			"--disable-native",
			x86 and "--enable-fat" or "--disable-fat",
		})
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	files.remove({ "usr/lib/libb2.la" })
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's known-answer tests (Arch Linux's check()), then the
		-- staged library.
		main = [[
			make -C "$SRC" check
			test -e "$ROOT/usr/lib/libb2.so.1"
			nm -D "$ROOT/usr/lib/libb2.so.1" | grep -q ' T blake2b$'
		]],
		dev = [[
			test -f "$ROOT/usr/include/blake2.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libb2)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
