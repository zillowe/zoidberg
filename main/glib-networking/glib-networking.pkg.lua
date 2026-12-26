local version = ZOI.VERSION or "2.90.1"
local meson = REQUIRE("meson")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Alpine Linux's APKBUILD and
-- Fedora's sources file (sha512). GNOME publishes no signature for it
-- (Arch Linux builds the git tag, unsigned).
local sha512 =
	"9d5ef7bfaa9ee00b10c65959528def32a48212fc4abf835aab940f893c0bde2c023c916ae4b714c21e2038ec7bd27795b3c8ea62b8ef75cdef4b10571e1c74f6"
local series = version:match("^(%d+%.%d+)")

-- GIO's TLS (GnuTLS) and proxy (libproxy and GNOME's proxy settings)
-- modules, as Arch Linux builds them, with upstream's tests. The modules
-- go to /usr/lib/gio/modules, whose cache @core/glib2's hook refreshes.

metadata({
	name = "glib-networking",
	repo = "main",
	version = version,
	-- As in Arch Linux, whose earlier glib-networking versions had larger
	-- numbers.
	epoch = 1,
	revision = "1",
	debug = { sub_package = true },
	description = "Network extensions for GLib (TLS and proxy GIO modules)",
	website = "https://gitlab.gnome.org/GNOME/glib-networking",
	git = "https://gitlab.gnome.org/GNOME/glib-networking",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The GNOME Project",
		website = "https://gitlab.gnome.org/GNOME/glib-networking",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "c", "library", "network", "tls", "glib", "gnome" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/glib-networking/"
					.. series
					.. "/glib-networking-"
					.. version
					.. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/glib-networking/"
					.. series
					.. "/glib-networking-"
					.. version
					.. ".tar.xz",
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
					-- upstream's TLS tests
					"zoi:@core/ca-certificates",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gnutls",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@main/gsettings-desktop-schemas:dev",
					"zoi:@main/gsettings-desktop-schemas:system",
					"zoi:@main/libproxy:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/gnutls",
			"zoi:@main/gsettings-desktop-schemas:system",
			"zoi:@main/libproxy",
		},
	},
})

local src = "glib-networking-" .. version

function build()
	meson.setup(src, "build", {
		"-Dgnutls=enabled",
		"-Dopenssl=disabled",
		"-Dlibproxy=enabled",
		"-Dgnome_proxy=enabled",
		"-Dinstalled_tests=false",
	})
	meson.compile("build")
end

function package()
	meson.install("build")
	zlicense(src .. "/COPYING")
	zlicense(src .. "/LICENSE_EXCEPTION")
end

function test()
	-- Upstream's tests (Arch Linux's check()), then the staged modules and
	-- the proxy resolver service. The build environment runs no hooks, so
	-- the schemas the GNOME proxy test reads are not compiled there.
	sh.run([[
		export GSETTINGS_SCHEMA_DIR="$PWD/schemas"
		mkdir "$GSETTINGS_SCHEMA_DIR"
		glib-compile-schemas --targetdir="$GSETTINGS_SCHEMA_DIR" /usr/share/glib-2.0/schemas
		meson test -C build --print-errorlogs -v
		for m in libgiognutls libgiolibproxy libgiognomeproxy; do
			test -f "$ROOT/usr/lib/gio/modules/$m.so"
		done
		readelf -d "$ROOT/usr/lib/gio/modules/libgiognutls.so" | grep -q 'libgnutls'
		readelf -d "$ROOT/usr/lib/gio/modules/libgiolibproxy.so" | grep -q 'libproxy'
		GIO_MODULE_DIR="$ROOT/usr/lib/gio/modules" gio-querymodules "$ROOT/usr/lib/gio/modules"
		grep -q 'gio-tls-backend' "$ROOT/usr/lib/gio/modules/giomodule.cache"
		rm "$ROOT/usr/lib/gio/modules/giomodule.cache"
	]])
	return true
end
