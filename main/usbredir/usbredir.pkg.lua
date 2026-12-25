local version = ZOI.VERSION or "0.15.0"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Fedora's sources file (sha512).
-- Arch Linux builds the git tag, unsigned.
local sha512 =
	"21e99fa419f35fabf7eb3f066a36d5b43a81fef818ceda42dc637566ff1c53ef02f9a81ad8ab32af3039e248c82eb708ae5de80f18b662d156d53221fc1d63fc"

-- USB redirection over the network (SPICE, QEMU), as Arch Linux builds
-- usbredir: libusbredirparser, libusbredirhost (libusb) and the usbredirect
-- tool with its man page, and upstream's tests. As Arch Linux, the hard-coded
-- -D_FORTIFY_SOURCE=2 is dropped from meson.build (the toolchain's flags set
-- it). Split into main (the libraries and usbredirect) and dev (headers, .so
-- links and pkg-config files).

local sources = {
	{
		url = "https://www.spice-space.org/download/usbredir/usbredir-" .. version .. ".tar.xz",
		sha512 = sha512,
	},
}

metadata({
	name = "usbredir",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "USB traffic redirection protocol",
	website = "https://www.spice-space.org/usbredir.html",
	git = "https://gitlab.freedesktop.org/spice/usbredir",
	license = "GPL-2.0-or-later AND LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Hans de Goede, Victor Toso and the usbredir contributors",
		website = "https://gitlab.freedesktop.org/spice/usbredir",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "usbredirect" },
		dev = {},
	},
	sub_provides = {
		main = { "libusbredirhost.so", "libusbredirparser.so" },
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
			libs = { "libusbredirhost.so.1", "libusbredirparser.so.1" },
			hints = { dnf = "usbredir", pacman = "usbredir", apt = "libusbredirhost1" },
		},
	},
	tags = { "c", "library", "usb", "spice", "remote-desktop" },
	sources = sources,
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/libusb",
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
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libusb",
				},
			},
			dev = {
				required = {
					"zoi:@core/libusb",
					"zoi:@main/usbredir",
				},
			},
		},
	},
})

local src = "usbredir-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libusbredirhost.so",
	"usr/lib/libusbredirparser.so",
	"usr/lib/pkgconfig",
}

function prepare()
	once.run("prepared", function()
		sh.run([[sed -i '/-D_FORTIFY_SOURCE=2/d' "$SRC/meson.build"]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dgit_werror=disabled",
			"-Dtools=enabled",
			"-Dtests=enabled",
			"-Dfuzzing=disabled",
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
	zlicense(src .. "/COPYING.LIB")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (as Arch Linux's check()), then the staged
		-- libraries and tool.
		main = [[
			meson test -C build --print-errorlogs
			test -e "$ROOT/usr/lib/libusbredirparser.so.1"
			readelf -d "$ROOT/usr/lib/libusbredirhost.so.1" | grep -q 'libusb-1.0'
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/usbredirect" --help >/dev/null
		]],
		dev = [[
			test -f "$ROOT/usr/include/usbredirparser.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libusbredirparser-0.5)" = "$VER"
			pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --exists libusbredirhost
		]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
