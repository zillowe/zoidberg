local version = ZOI.VERSION or "51.2"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file
-- (sha512). Arch Linux checks the git tag's signature; the tarball itself is
-- not signed.
local sha512 = "11a79e549ade81b7f7a3d0c82a79e404eecd05b3a1f2f4b5194271631f249f256886740163c559f0fc26a30225b39beafe5e5c1ce5d34236dc57a97c582c787c"
local major = version:match("^(%d+)")

-- GNOME's screen reader, as Arch Linux builds it: Orca (Python, on AT-SPI)
-- with speech through Speech Dispatcher, braille through BrlAPI (brltty)
-- and contracted braille through liblouis, sounds through GStreamer, mouse
-- review (libwnck), its D-Bus remote control interface (dasbus), MathCAT
-- math speech and braille (the mathcat-py Rust subproject, its crates
-- fetched by Cargo from the locked Cargo.lock in prepare(), as Arch Linux
-- does, with Arch's Cargo profile), the systemd user unit and autostart
-- entry, the user help (Mallard, through itstool) and the manual page. As
-- Arch Linux, without the experimental Spiel speech provider
-- (-Dspiel=false). Upstream's tests (pytest) run on an Xvfb display with a
-- session bus, as Arch Linux's check(); test() also checks the staged
-- files.

metadata({
	name = "orca",
	repo = "main/gnome",
	version = version,
	revision = "2",
	description = "Screen reader for individuals who are blind or visually impaired",
	website = "https://orca.gnome.org/",
	git = "https://gitlab.gnome.org/GNOME/orca",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Joanmarie Diggs and the Orca contributors",
		website = "https://gitlab.gnome.org/GNOME/orca",
	},
	bins = { "orca" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "orca" },
		hints = { dnf = "orca", pacman = "orca", apt = "orca" },
	},
	tags = { "python", "accessibility", "screen-reader", "gnome", "braille" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/orca/" .. major .. "/orca-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/orca/" .. major .. "/orca-" .. version .. ".tar.xz",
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
					"zoi:@core/gettext",
					"zoi:@core/glib2:devel",
					"zoi:@core/itstool",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					-- cargo and rustc, MathCAT.
					"zoi:@core/rust",
					"zoi:@core/systemd",
					"zoi:@main/at-spi2-core:dev",
					"zoi:@main/gnome/gtk3",
					"zoi:@main/gnome/yelp-tools",
					"zoi:@main/python/dasbus",
					"zoi:@main/python/pygobject",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/brltty:python",
			"zoi:@core/glib2",
			"zoi:@core/gobject-introspection:runtime",
			"zoi:@core/hicolor-icon-theme",
			"zoi:@core/liblouis",
			"zoi:@core/python",
			"zoi:@core/python/babel",
			"zoi:@core/python/psutil",
			"zoi:@core/speech-dispatcher",
			"zoi:@main/at-spi2-core",
			"zoi:@main/dconf",
			"zoi:@main/gnome/gtk3",
			"zoi:@main/gnome/libwnck3",
			"zoi:@main/gsettings-desktop-schemas",
			-- playbin, audiotestsrc and the basic decoders; pulsesink.
			"zoi:@main/gstreamer/gst-plugins-base",
			"zoi:@main/gstreamer/gst-plugins-good",
			"zoi:@main/gstreamer",
			"zoi:@main/pango",
			"zoi:@main/python/dasbus",
			"zoi:@main/python/dbus-python",
			"zoi:@main/python/pycairo",
			"zoi:@main/python/pygobject",
			"zoi:@main/python/setproctitle",
			"zoi:@main/xorg/xkbcomp",
			"zoi:@main/xorg/xmodmap",
		},
	},
	test = {
		required = {
			-- upstream's tests (Arch Linux's checkdepends)
			"zoi:@core/dbus",
			"zoi:@core/python/pytest",
			"zoi:@core/python/pytest-mock",
			"zoi:@main/xorg/xvfb",
			-- what Orca's modules import
			"zoi:@core/python/babel",
			"zoi:@core/python/psutil",
			"zoi:@main/python/dbus-python",
			"zoi:@main/python/setproctitle",
		},
	},
})

local src = "orca-" .. version

function prepare()
	-- MathCAT's crates, fetched into the build directory (CARGO_HOME), so
	-- the offline build below finds them.
	once.run("prepared", function()
		sh.run([[
			export CARGO_HOME="$PWD/cargo-home"
			cargo fetch --locked --target "$(rustc -vV | sed -n 's/host: //p')" \
				--manifest-path "$SRC/subprojects/mathcat-py/Cargo.toml"
		]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Dspiel=false", "-Dmathcat=true" })
		-- Arch Linux's Cargo profile; the fetched crates, offline.
		sh.run([[
			export CARGO_HOME="$PWD/cargo-home" CARGO_NET_OFFLINE=true
			export CARGO_PROFILE_RELEASE_LTO=true CARGO_PROFILE_RELEASE_CODEGEN_UNITS=1
			meson compile -C build -j"$(nproc)"
		]])
	end)
end

function package()
	sh.run([[CARGO_HOME="$PWD/cargo-home" CARGO_NET_OFFLINE=true meson install -C build --no-rebuild --destdir "$ROOT"]])
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests, as Arch Linux's check().
	sh.run([[
		dbus-run-session xvfb-run -a -s '-nolisten local' \
			meson test -C build --print-errorlogs
	]])
	-- The staged program, its modules, units, help and manual page.
	sh.run([=[
		test -x "$ROOT/usr/bin/orca"
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		test -f "$site/orca/orca.py"
		grep -q "^version *= *\"$VER\"" "$site/orca/orca_platform.py"
		test -f "$ROOT/usr/share/applications/orca.desktop"
		test -f "$ROOT/usr/lib/systemd/user/orca.service"
		test -f "$ROOT/etc/xdg/autostart/orca-autostart.desktop"
		ls "$ROOT"/usr/share/man/man1/orca.1* >/dev/null
		test -d "$ROOT/usr/share/help/C/orca"
		ls "$site"/orca/libmathcat_py.so >/dev/null
		test -d "$ROOT/usr/share/mathcat/Rules"
	]=], { VER = version })
	return true
end
