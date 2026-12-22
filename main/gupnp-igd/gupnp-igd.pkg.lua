local version = ZOI.VERSION or "1.6.0"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file and
-- Gentoo's Manifest (sha512). GNOME publishes no signature for it (Arch
-- Linux builds the unsigned git tag).
local sha512 =
	"ebec5f9d7fafc3614dc1c503aa86c7675aedfa05325554576160eaa83386b3da1fef72ef3c79a6fe7213fe64efcb24296ef99da87e90073813af3306df89a7bd"
local series = version:match("^(%d+%.%d+)")

-- GUPnP-IGD, the library that maps ports on UPnP Internet Gateway Devices
-- (on GUPnP, @main/gupnp), as Arch Linux builds it: the introspection
-- data and the API reference (gtk-doc). libnice (@main/libnice) uses it
-- for UPnP port mapping. Upstream's tests need a network with
-- multicast; as Arch Linux, they run in test() without failing it.
--   main: libgupnp-igd-1.6 and its typelib
--   dev:  headers, .so link, pkg-config file, GIR and the API reference

metadata({
	name = "gupnp-igd",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library to handle UPnP IGD port mapping",
	website = "https://gitlab.gnome.org/GNOME/gupnp-igd",
	git = "https://gitlab.gnome.org/GNOME/gupnp-igd",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Olivier Crête and the GUPnP contributors",
		website = "https://gitlab.gnome.org/GNOME/gupnp-igd",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libgupnp-igd-1.6.so" },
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
			libs = { "libgupnp-igd-1.6.so.0" },
			hints = { dnf = "gupnp-igd", pacman = "gupnp-igd", apt = "libgupnp-igd-1.6-0" },
		},
	},
	tags = { "c", "library", "upnp", "nat", "network", "gnome" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/gupnp-igd/" .. series .. "/gupnp-igd-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/gupnp-igd/" .. series .. "/gupnp-igd-" .. version .. ".tar.xz",
			},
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
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/gtk-doc",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@main/gssdp:dev",
					"zoi:@main/gupnp:dev",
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
					"zoi:@main/gssdp",
					"zoi:@main/gupnp",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/gupnp-igd",
					"zoi:@main/gupnp:dev",
				},
			},
		},
	},
})

local src = "gupnp-igd-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libgupnp-igd-1.6.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
	"usr/share/gtk-doc",
}

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Dgtk_doc=true" })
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
		-- Upstream's tests (as Arch Linux's check(), which ignores their
		-- result), then the staged library.
		main = [[
			meson test -C build --print-errorlogs || true
			test -e "$ROOT/usr/lib/libgupnp-igd-1.6.so.0"
			readelf -d "$ROOT/usr/lib/libgupnp-igd-1.6.so.0" | grep -q 'libgupnp-1\.6'
			test -s "$ROOT/usr/lib/girepository-1.0/GUPnPIgd-1.6.typelib"
		]],
		dev = [[
			test -f "$ROOT/usr/include/gupnp-igd-1.6/libgupnp-igd/gupnp-simple-igd.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion gupnp-igd-1.6)" = "$VER"
			test -f "$ROOT/usr/share/gtk-doc/html/gupnp-igd/index.html"
		]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
