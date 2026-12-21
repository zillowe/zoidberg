local version = ZOI.VERSION or "0.2.0"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the tag, as Arch Linux builds it; matches Arch's
-- sha512sums.
local sha512 =
	"b7e7cd412ce7b62b2c0908427448bc88ca3bddd18823694744a98aa9e15e4f4daa7f3621f1005642e5d3072b40dc72f234c8a3f37ef01e0ca5b2ccbc4f90d5c2"

-- Audio Video Transport Protocol (IEEE 1722) for Time-Sensitive Networking, as
-- Arch Linux builds it (Rocky Linux leaves it to EPEL), split into main and
-- dev. Upstream's unit tests run against cmocka.

metadata({
	name = "libavtp",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Audio Video Transport Protocol (AVTP, IEEE 1722) library",
	website = "https://github.com/Avnu/libavtp",
	git = "https://github.com/Avnu/libavtp",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Intel Corporation and the Avnu Alliance",
		website = "https://github.com/Avnu/libavtp",
	},
	-- main: libavtp.so.0
	-- dev: its headers, libavtp.so and pkg-config file
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libavtp.so" },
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
			libs = { "libavtp.so.0" },
			hints = { pacman = "libavtp", apt = "libavtp0" },
		},
	},
	tags = {
		"c",
		"library",
		"audio",
		"video",
		"networking",
	},
	sources = {
		{
			url = "https://github.com/Avnu/libavtp/archive/v" .. version .. "/libavtp-v" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cmocka",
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
					"zoi:@core/libavtp",
				},
			},
		},
	},
})

local src = "libavtp-" .. version

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Dtests=enabled" })
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, then each sub-package keeps its files (as Rocky
	-- Linux's %files lists them); no libtool archives.
	meson.install("build")
	if sub == "main" then
		files.keep({ "usr/lib/libavtp.so.*" })
	elseif sub == "dev" then
		files.remove({ "usr/lib/libavtp.so.*" })
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "main" then
		meson.test("build")
	end
	local checks = {
		main = [[
			test -e "$ROOT/usr/lib/libavtp.so.0"
		]],
		dev = [[
			test -f "$ROOT/usr/include/avtp.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" avtp
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
