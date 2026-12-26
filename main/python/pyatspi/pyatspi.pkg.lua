local version = ZOI.VERSION or "2.58.2"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file and
-- Alpine Linux's APKBUILD (sha512). Arch Linux builds the same tag from
-- git. GNOME publishes no signature for it.
local sha512 =
	"2e6fb18b3bd4bcad4ee25eb53cf4fade0030a1921a861e0a39c89a492dd382cd20071af93207033d9eaed59ae15319245e3e9221678aba5f8cf1790865057a9c"
local series = version:match("^(%d+%.%d+)")

-- pyatspi, the Python bindings for the AT-SPI accessibility bus (on
-- at-spi2-core's Atspi typelib through PyGObject), which Orca, Accerciser
-- and accessibility test tools (dogtail) use. Built as Arch Linux's
-- python-atspi, with upstream's tests (a test application on a private
-- session bus, dbus-python).

metadata({
	name = "pyatspi",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Python bindings for D-Bus AT-SPI",
	website = "https://gitlab.gnome.org/GNOME/pyatspi2",
	git = "https://gitlab.gnome.org/GNOME/pyatspi2",
	license = "LGPL-2.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Mike Gorse and the GNOME accessibility team",
		website = "https://gitlab.gnome.org/GNOME/pyatspi2",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-pyatspi", pacman = "python-atspi", apt = "python3-pyatspi" },
	},
	tags = { "python", "library", "accessibility", "dbus" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/pyatspi/" .. series .. "/pyatspi-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/pyatspi/" .. series .. "/pyatspi-" .. version .. ".tar.xz",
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
					-- the test applications (libdbus) and the test run
					"zoi:@core/dbus",
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/tar",
					"zoi:@core/libxml2",
					"zoi:@core/xz",
					"zoi:@main/at-spi2-core:dev",
					-- checked by meson when the tests are on
					"zoi:@main/python/dbus-python",
					"zoi:@main/python/pygobject",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glib2",
			"zoi:@core/python",
			"zoi:@main/at-spi2-core",
			"zoi:@main/python/pygobject",
		},
	},
})

local src = "pyatspi-" .. version

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Denable_tests=true" })
		meson.compile("build")
	end)
end

function package()
	meson.install("build")
	zlicense(src .. "/COPYING")
	zdoc(src .. "/NEWS")
	zdoc(src .. "/README.md")
end

function test()
	-- Upstream's tests on a private session bus (as Arch Linux's check()),
	-- then the staged module: it imports with the Atspi typelib and knows
	-- the AT-SPI roles and states.
	-- The accessibility bus wants compiled settings schemas, which come from
	-- an install hook that does not run here.
	sh.run([[
		install -d test-schemas
		glib-compile-schemas --targetdir=test-schemas /usr/share/glib-2.0/schemas
		install -d -m700 test-run
		env -u NO_AT_BRIDGE GSETTINGS_BACKEND=memory GSETTINGS_SCHEMA_DIR="$PWD/test-schemas" \
			XDG_RUNTIME_DIR="$PWD/test-run" \
			dbus-run-session -- meson test -C build --print-errorlogs
	]])
	sh.run([=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - <<'PY'
import pyatspi
assert pyatspi.ROLE_PUSH_BUTTON is not None
assert pyatspi.STATE_FOCUSED is not None
assert callable(pyatspi.Registry.getDesktop)
PY
	]=])
	return true
end
