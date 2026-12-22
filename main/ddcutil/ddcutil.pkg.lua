local version = ZOI.VERSION or "3.0.2"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the v3.0.2 tag (Arch Linux builds the same tag from
-- git; upstream signs nothing). The hash matches Alpine Linux's APKBUILD and
-- Fedora's sources file (sha512).
local sha512 =
	"4baefb5199fc45db8c508c850e74a4a6b4921d367c62890b909840c8ff143865a48434c15c3888914493fe7b1bf284c876ede268c1eb122a4d3e36ba856dbaf7"

-- Queries and changes monitor settings (brightness, input) over DDC/CI and
-- USB, as Arch Linux builds it (configure regenerated as Arch does, no build
-- timestamp): DRM, X11 (RandR), USB monitor and udev support. KDE's
-- PowerDevil and GNOME extensions control external monitors' brightness
-- through libddcutil. Split into:
--   main: ddcutil, libddcutil.so.5, the udev rules giving the i2c group
--         access to the monitors' I2C buses, and the manual page
--   dev:  libddcutil's headers, .so link and pkg-config file
-- /dev/i2c-* need the i2c-dev module, which i2c-tools loads at boot.

metadata({
	name = "ddcutil",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Query and change monitor settings using DDC/CI and USB",
	website = "https://www.ddcutil.com/",
	git = "https://github.com/rockowitz/ddcutil",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Sanford Rockowitz",
		website = "https://github.com/rockowitz",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "ddcutil" },
		dev = {},
	},
	sub_provides = {
		main = { "libddcutil.so" },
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
			libs = { "libddcutil.so.5" },
			commands = { "ddcutil" },
			hints = { dnf = "ddcutil", pacman = "ddcutil", apt = "ddcutil" },
		},
	},
	tags = { "c", "cli", "library", "hardware", "monitor", "i2c" },
	sources = {
		{
			url = "https://github.com/rockowitz/ddcutil/archive/v" .. version .. ".tar.gz",
			name = "ddcutil-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/acl:dev",
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/jansson",
					"zoi:@core/libdrm",
					"zoi:@core/libtool",
					"zoi:@core/libusb",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/systemd:libs",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxext:dev",
					"zoi:@core/xorg/libxrandr:dev",
					"zoi:@main/i2c-tools",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/acl",
					"zoi:@core/dbus",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/jansson",
					"zoi:@core/libdrm",
					"zoi:@core/libusb",
					"zoi:@core/systemd:libs",
					"zoi:@core/xorg/libx11",
					"zoi:@core/xorg/libxext",
					"zoi:@core/xorg/libxrandr",
					"zoi:@main/i2c-tools",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/ddcutil",
				},
			},
		},
	},
})

local src = "ddcutil-" .. version
local dev_files = { "usr/include", "usr/lib/libddcutil.so", "usr/lib/pkgconfig" }

function prepare()
	once.run("prepared", function()
		sh.run([[cd "$SRC" && autoreconf -fiv]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static", "--disable-build-timestamp" })
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[find "$ROOT" -name '*.la' -delete]])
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
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			"$ROOT/usr/bin/ddcutil" --version | grep -F "$VER"
			test -e "$ROOT/usr/lib/libddcutil.so.5"
			readelf -d "$ROOT/usr/lib/libddcutil.so.5" | grep -q 'libdrm'
			ls "$ROOT"/usr/lib/udev/rules.d/*ddcutil*.rules >/dev/null
			ls "$ROOT"/usr/share/man/man1/ddcutil.1* >/dev/null
		]],
		dev = [[
			test -f "$ROOT/usr/include/ddcutil_c_api.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" ddcutil
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
