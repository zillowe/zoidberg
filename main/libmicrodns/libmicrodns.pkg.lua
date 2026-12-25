local version = ZOI.VERSION or "0.2.0"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the tag; matches Arch Linux's sha512sums. Upstream
-- publishes no signature.
local sha512 =
	"6389ad9edaf1af7c831e8c05e4800964b13cf0eed2063fa3675e7b87c49428ae7b68ac4ed1e742ed5d46ea3ded190e3de076e73ebf167422505257d7b1a03e25"

-- As Arch Linux builds it, with upstream's tests and without the example
-- programs. main has libmicrodns; dev the headers, .so link and pkg-config
-- file.

metadata({
	name = "libmicrodns",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Minimal mDNS resolver and announcer library",
	website = "https://github.com/videolabs/libmicrodns",
	git = "https://github.com/videolabs/libmicrodns",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "VideoLabs and the libmicrodns contributors",
		website = "https://github.com/videolabs/libmicrodns",
	},
	-- main: libmicrodns.so.1
	-- dev: the headers, libmicrodns.so and pkg-config file
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libmicrodns.so" },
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
			libs = { "libmicrodns.so.1" },
			hints = { dnf = "libmicrodns", pacman = "libmicrodns", apt = "libmicrodns1" },
		},
	},
	tags = {
		"c",
		"library",
		"networking",
		"mdns",
	},
	sources = {
		{
			url = "https://github.com/videolabs/libmicrodns/archive/" .. version .. "/libmicrodns-" .. version .. ".tar.gz",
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
					"zoi:@core/meson",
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
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@main/libmicrodns",
				},
			},
		},
	},
})

local src = "libmicrodns-" .. version
local dev_files = { "usr/include", "usr/lib/libmicrodns.so", "usr/lib/pkgconfig" }

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dexamples=disabled",
			"-Dtests=enabled",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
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
		-- Upstream's tests (parsing and building mDNS packets).
		main = [[
			meson test -C build --print-errorlogs
			test -e "$ROOT/usr/lib/libmicrodns.so.1"
		]],
		dev = [[
			test -f "$ROOT/usr/include/microdns/microdns.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion microdns)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
