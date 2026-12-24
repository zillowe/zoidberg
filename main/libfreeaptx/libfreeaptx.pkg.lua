local version = ZOI.VERSION or "0.2.2"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the tag; the hash matches Alpine Linux's sha512sums.
-- Arch Linux builds the git tag. Upstream publishes no signature.
local sha512 =
	"b3f2cc449da0269971f5be4bb0c027ba5e6630405abb8c67f4d9d4b651332d1ae184271e3830c661d9b165624460a15c1b678dbab81212e2f507e4f2e63194a8"

-- As Arch Linux builds it: upstream's Makefile with the distribution's flags.
-- main has libfreeaptx and the freeaptxenc and freeaptxdec tools; dev the
-- header, .so link and pkg-config file.

metadata({
	name = "libfreeaptx",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Free implementation of the aptX and aptX HD Bluetooth audio codecs",
	website = "https://github.com/iamthehorker/libfreeaptx",
	git = "https://github.com/iamthehorker/libfreeaptx",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Pali Rohár, Hunter Wardlaw and the libfreeaptx contributors",
		website = "https://github.com/iamthehorker/libfreeaptx",
	},
	-- main: libfreeaptx.so.0, freeaptxenc and freeaptxdec
	-- dev: the header, libfreeaptx.so and pkg-config file
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "freeaptxdec", "freeaptxenc" },
		dev = {},
	},
	sub_provides = {
		main = { "libfreeaptx.so" },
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
			libs = { "libfreeaptx.so.0" },
			hints = { dnf = "libfreeaptx", pacman = "libfreeaptx", apt = "libfreeaptx0" },
		},
	},
	tags = {
		"c",
		"library",
		"audio",
		"codec",
		"bluetooth",
	},
	sources = {
		{
			url = "https://github.com/iamthehorker/libfreeaptx/archive/"
				.. version
				.. "/libfreeaptx-"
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
					"zoi:@core/gcc",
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
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@main/libfreeaptx",
				},
			},
		},
	},
})

local src = "libfreeaptx-" .. version
local dev_files = { "usr/include", "usr/lib/libfreeaptx.so", "usr/lib/pkgconfig" }

function build()
	once.run("built", function()
		-- As Arch Linux's _make: the distribution's flags, /usr.
		sh.run(
			[[make -C "$SRC" -j"$(nproc)" CPPFLAGS="${CPPFLAGS:-}" CFLAGS="${CFLAGS:-}" LDFLAGS="${LDFLAGS:-}" PREFIX=/usr]],
			{ SRC = src }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	sh.run(
		[[make -C "$SRC" CPPFLAGS="${CPPFLAGS:-}" CFLAGS="${CFLAGS:-}" LDFLAGS="${LDFLAGS:-}" PREFIX=/usr DESTDIR="$ROOT" install]],
		{ SRC = src }
	)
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
		-- No upstream tests: a round trip of noise through the encoder and
		-- decoder.
		main = [[
			test -e "$ROOT/usr/lib/libfreeaptx.so.0"
			head -c 24576 /dev/urandom > t.raw
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/freeaptxenc" < t.raw > t.aptx
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/freeaptxdec" < t.aptx > t.out
			test -s t.out
			rm t.raw t.aptx t.out
		]],
		dev = [[
			test -f "$ROOT/usr/include/freeaptx.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libfreeaptx)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
