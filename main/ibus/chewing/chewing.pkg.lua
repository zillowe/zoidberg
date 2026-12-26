local version = ZOI.VERSION or "2.2.0"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (Codeberg release asset); the hash matches
-- Arch Linux's PKGBUILD and Fedora's sources file (sha512), and the
-- tarball is checked against its signature with the key Arch Linux lists
-- (the committed key is upstream's release.pgp from the tagged tree, the
-- same key as @main/libchewing's; the signature is made by its signing
-- subkey).
local sha512 =
	"7b0e9b9e7830f70b1e47ab08cb5bb02a6e5af63da640f534b48f6027041d907eb10dc5d474ef2dc7905c17a9d62cc1ffec9cac6ea266de00b10329f32aa3d61a"
-- The Libchewing Signing Key <release@chewing.im>.
local signing_keys = { "083B3CAB64267E5BAB7159673EF0C673DADCC30C" }

-- IBus's Chewing engine, the intelligent Zhuyin (Bopomofo) input method
-- for Traditional Chinese, on libchewing (@main/libchewing), as Arch Linux
-- builds it (CMake): the engine and its GTK 4 / libadwaita setup tool, in
-- /usr/lib/ibus. Upstream's tests run in test() under Xvfb and a D-Bus
-- session, with the settings schema compiled first, as Arch Linux's
-- check() runs them. Fedora Workstation installs it by default (its
-- input-methods group).

metadata({
	name = "chewing",
	repo = "main/ibus",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Chinese Chewing Engine for IBus Framework",
	website = "https://codeberg.org/chewing/ibus-chewing",
	git = "https://codeberg.org/chewing/ibus-chewing",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Chewing Project",
		website = "https://chewing.im/",
	},
	replaces = { "@main/ibus-chewing<=2.2.0" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "ibus-chewing", pacman = "ibus-chewing", apt = "ibus-chewing" },
	},
	tags = { "c", "input-method", "i18n", "chinese" },
	sources = {
		{
			url = "https://codeberg.org/chewing/ibus-chewing/releases/download/v"
				.. version
				.. "/ibus-chewing-"
				.. version
				.. ".tar.xz",
			sha512 = sha512,
			sig = ".asc",
			keys = signing_keys,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cmake",
					"zoi:@core/dbus",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gnome/libadwaita:dev",
					"zoi:@main/ibus:dev",
					"zoi:@main/libchewing:dev",
					-- Tests: IBus's settings schemas, and Arch Linux's checkdepends.
					"zoi:@main/ibus",
					"zoi:@main/xorg/xvfb",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/hicolor-icon-theme",
			"zoi:@main/gnome/gtk4",
			"zoi:@main/gnome/libadwaita",
			"zoi:@main/ibus",
			"zoi:@main/ibus:libibus",
			"zoi:@main/libchewing",
		},
	},
})

local src = "ibus-chewing-" .. version

function build()
	once.run("built", function()
		-- GLIB_COMPILE_SCHEMAS=OFF: the install step would compile the
		-- build host's /usr/share/glib-2.0/schemas (not the staged root);
		-- glib2's hook compiles them on the installed system.
		cmake.configure(src, "build", {
			"-DCMAKE_INSTALL_LIBEXECDIR=/usr/lib/ibus",
			"-DGLIB_COMPILE_SCHEMAS=OFF",
		})
		cmake.build("build")
	end)
end

function package()
	cmake.install("build")
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests (as Arch Linux's check(): the schema compiled into
	-- the build tree, a display and a session bus), then the staged
	-- engine, setup tool and component.
	sh.run([[
		# An install hook compiles IBus's schemas, which does not run here.
		glib-compile-schemas /usr/share/glib-2.0/schemas
		export GSETTINGS_SCHEMA_DIR="$PWD/build/bin"
		glib-compile-schemas "$SRC/src/setup" --targetdir "$GSETTINGS_SCHEMA_DIR"
		xvfb-run -a dbus-run-session -- ctest --test-dir build --output-on-failure
		readelf -d "$ROOT/usr/lib/ibus/ibus-engine-chewing" | grep -q 'libchewing\.so'
		readelf -d "$ROOT/usr/lib/ibus/ibus-setup-chewing" | grep -q 'libadwaita-1\.so'
		comp="$ROOT/usr/share/ibus/component/chewing.xml"
		grep -q '/usr/lib/ibus/ibus-engine-chewing' "$comp"
		grep -q '<setup>/usr/lib/ibus/ibus-setup-chewing</setup>' "$comp"
		test -f "$ROOT/usr/share/glib-2.0/schemas/org.freedesktop.IBus.Chewing.gschema.xml"
	]], { SRC = src })
	return true
end
