local version = ZOI.VERSION or "0.19.1"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha512sums; the release is also checked against its
-- signature.
local sha512 =
	"24d86b191327a2d4c6dd3b7eceb80e5bbc92da0eaa269285089049c15d6ca7039308303f2a0f8e64262ad6c3950dc147cf887f9f29584c8625997369b225c8e8"
-- Alan Coopersmith, who signs X.Org releases (listed by Arch Linux).
local signing_keys = {
	"3AB285232C46AE43D8E192F4DAB0F78EA6E7E2D2",
}

-- As Rocky Linux's libpciaccess and libpciaccess-devel. Device names come from
-- hwdata's pci.ids.

metadata({
	name = "libpciaccess",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Generic PCI access library (from X.Org)",
	website = "https://gitlab.freedesktop.org/xorg/lib/libpciaccess",
	git = "https://gitlab.freedesktop.org/xorg/lib/libpciaccess",
	-- As Rocky Linux.
	license = "HPND AND MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The X.Org Foundation",
		website = "https://www.x.org/",
	},
	-- main: libpciaccess.so.0
	-- dev: its header, libpciaccess.so and pkg-config file
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libpciaccess.so" },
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
			libs = { "libpciaccess.so.0" },
			hints = { dnf = "libpciaccess", pacman = "libpciaccess", apt = "libpciaccess0" },
		},
	},
	tags = {
		"c",
		"library",
		"hardware",
		"pci",
		"xorg",
	},
	sources = {
		{
			url = "https://xorg.freedesktop.org/releases/individual/lib/libpciaccess-" .. version .. ".tar.xz",
			sha512 = sha512,
			sig = ".sig",
			keys = signing_keys,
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
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/hwdata",
					"zoi:@core/zlib",
				},
			},
			dev = {
				required = {
					"zoi:@core/libpciaccess",
				},
			},
		},
	},
})

local src = "libpciaccess-" .. version

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Dpci-ids=/usr/share/hwdata", "-Dzlib=enabled" })
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, then each sub-package keeps its files (as Rocky
	-- Linux's %files lists them); no libtool archives.
	meson.install("build")
	if sub == "main" then
		files.keep({ "usr/lib/libpciaccess.so.*" })
	elseif sub == "dev" then
		files.remove({ "usr/lib/libpciaccess.so.*" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			meson test -C build --print-errorlogs
			test -e "$ROOT/usr/lib/libpciaccess.so.0"
		]],
		dev = [[
			test -f "$ROOT/usr/include/pciaccess.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" pciaccess
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
