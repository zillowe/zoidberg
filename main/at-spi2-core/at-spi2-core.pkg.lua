local version = ZOI.VERSION or "2.62.2"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Alpine Linux's APKBUILD and
-- Fedora's sources file (sha512). GNOME publishes no signature for it
-- (Arch Linux builds the git tag signed by Mike Gorse, which needs a
-- checkout).
local sha512 =
	"adff72411426d2ae13b492a5a7a3e63d1e93dd92fef24114656fd16991acd866a6c706d3ce70057838c9e5892147e9032d116ccbfa3e8af2324e5ba1e391d262"
local series = version:match("^(%d+%.%d+)")

-- The accessibility stack, as Arch Linux builds it: libatspi, the
-- accessibility bus launcher (on dbus-broker, as Arch Linux) and registry
-- daemon, and ATK and the ATK bridge (formerly the separate atk and
-- at-spi2-atk, merged upstream into this tree), with the introspection
-- data, the API reference (gi-docgen) and upstream's tests on a private
-- session bus. The GTK 2 module is off, as Arch Linux. The developer
-- documentation (Sphinx) is built along with the API reference.
-- Split into main (the libraries, daemons, units, typelibs and the GTK
-- module of the ATK bridge), dev (headers, .so links, pkg-config files and
-- GIR) and docs (Arch's at-spi2-core-docs).

metadata({
	name = "at-spi2-core",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Accessibility: AT-SPI D-Bus protocol, daemons, ATK and the ATK bridge",
	website = "https://gitlab.gnome.org/GNOME/at-spi2-core",
	git = "https://gitlab.gnome.org/GNOME/at-spi2-core",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Mike Gorse and the GNOME accessibility contributors",
		website = "https://gitlab.gnome.org/GNOME/at-spi2-core",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libatspi.so", "libatk-1.0.so", "libatk-bridge-2.0.so" },
		dev = {},
		docs = {},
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
			libs = { "libatspi.so.0", "libatk-1.0.so.0", "libatk-bridge-2.0.so.0" },
			hints = { dnf = "at-spi2-core", pacman = "at-spi2-core", apt = "libatspi2.0-0" },
		},
	},
	tags = { "c", "library", "accessibility", "dbus", "gnome" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/at-spi2-core/" .. series .. "/at-spi2-core-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/at-spi2-core/" .. series .. "/at-spi2-core-" .. version .. ".tar.xz",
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
					"zoi:@core/dbus",
					"zoi:@core/dbus-broker",
					"zoi:@core/gcc",
					"zoi:@core/gi-docgen",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/libxml2",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python/sphinx",
					"zoi:@core/systemd",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxi:dev",
					"zoi:@core/xorg/libxtst:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/dbus",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/systemd:libs",
					"zoi:@core/xorg/libx11",
					"zoi:@core/xorg/libxi",
					"zoi:@core/xorg/libxtst",
					"zoi:@main/gsettings-desktop-schemas",
					-- The bus launcher reads the X root window's AT_SPI_BUS.
					"zoi:@main/xorg/xprop",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					-- atspi-2.pc requires their pkg-config files
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxi:dev",
					"zoi:@core/xorg/libxtst:dev",
					"zoi:@main/at-spi2-core",
				},
			},
			docs = {},
		},
	},
})

local src = "at-spi2-core-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libatspi.so",
	"usr/lib/libatk-1.0.so",
	"usr/lib/libatk-bridge-2.0.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
}

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Ddefault_bus=dbus-broker",
			"-Ddocs=true",
			"-Dgtk2_atk_adaptor=false",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.remove(dev_files)
		files.remove({ "usr/share/doc" })
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "docs" then
		files.keep({ "usr/share/doc" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests on a private session bus (Arch Linux's check()),
		-- then the staged libraries and daemons. The tests ask D-Bus for
		-- the accessibility bus. Arch Linux has its last at-spi2-core
		-- installed for that; here a second build, in a prefix of its own,
		-- starts it, with the one setting its launcher reads.
		main = [[
			bus="$PWD/test-bus"
			meson setup "$SRC" "$bus" --prefix="$bus/root" --libdir=lib \
				-Ddefault_bus=dbus-daemon -Duse_systemd=false \
				-Dintrospection=disabled -Dgtk2_atk_adaptor=false
			meson install -C "$bus"
			mkdir "$bus/schemas"
			install -d -m700 "$bus/run"
			printf '%s\n' '<schemalist>' \
				'<schema id="org.gnome.desktop.interface" path="/org/gnome/desktop/interface/">' \
				'<key name="toolkit-accessibility" type="b"><default>false</default></key>' \
				'</schema></schemalist>' > "$bus/schemas/interface.gschema.xml"
			glib-compile-schemas "$bus/schemas"
			env -u NO_AT_BRIDGE GSETTINGS_BACKEND=memory GSETTINGS_SCHEMA_DIR="$bus/schemas" \
				XDG_RUNTIME_DIR="$bus/run" XDG_DATA_DIRS="$bus/root/share:/usr/share" \
				LD_LIBRARY_PATH="$bus/root/lib" \
				dbus-run-session -- meson test -C build --print-errorlogs
			for lib in libatspi.so.0 libatk-1.0.so.0 libatk-bridge-2.0.so.0; do
				test -e "$ROOT/usr/lib/$lib"
			done
			test -x "$ROOT/usr/lib/at-spi-bus-launcher"
			test -x "$ROOT/usr/lib/at-spi2-registryd"
			grep -q 'dbus-broker' "$ROOT/usr/share/defaults/at-spi2/accessibility.conf" \
				|| strings "$ROOT/usr/lib/at-spi-bus-launcher" | grep -q 'dbus-broker'
			test -f "$ROOT/usr/lib/systemd/user/at-spi-dbus-bus.service"
			for t in Atspi-2.0 Atk-1.0; do
				test -s "$ROOT/usr/lib/girepository-1.0/$t.typelib"
			done
		]],
		dev = [[
			test -f "$ROOT/usr/include/at-spi-2.0/atspi/atspi.h"
			test -f "$ROOT/usr/include/atk-1.0/atk/atk.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion atspi-2)" = "$VER"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" atk atk-bridge-2.0
			test -s "$ROOT/usr/share/gir-1.0/Atk-1.0.gir"
		]],
		docs = [[ls "$ROOT"/usr/share/doc/libatspi/index.html "$ROOT"/usr/share/doc/atk/index.html >/dev/null]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
