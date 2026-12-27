local version = ZOI.VERSION or "49.0"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME GitLab's archive of the tag, pinned by hash: upstream publishes no
-- tarball, only signed git tags (Arch Linux builds the tag). When the hash
-- was pinned, the tag's signature was checked against Richard Hughes's key
-- (163EB50119225DB3DF8F49EA17ACBA8DFA970E17, the one Arch Linux lists), and
-- the archive was checked to be identical to the signed tag's tree.
local sha512 =
	"cd6eddf0ccfd3239a0b998c4570470934a9e9ee08cbce8fd53b4689bf461ca492629f2d7f17048ee41deeb73b5d900dae49cb2b904134e7e4dec9f5ac5d5e3c9"

-- GNOME Firmware, the graphical front end of fwupd: it shows the devices
-- with updatable firmware, and installs, reinstalls and downgrades their
-- releases. Built as Arch Linux builds gnome-firmware, with the man page
-- (help2man). ConsoleKit support is off: systemd-logind restarts the
-- computer.
-- The patch is upstream's fix from after 49.0: a release whose
-- confirmation was cancelled got installed when a later dialog was
-- accepted.

metadata({
	name = "gnome-firmware",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Install firmware on devices supported by fwupd",
	website = "https://gitlab.gnome.org/World/gnome-firmware",
	git = "https://gitlab.gnome.org/World/gnome-firmware",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Richard Hughes and the GNOME Firmware contributors",
		website = "https://gitlab.gnome.org/World/gnome-firmware",
	},
	bins = { "gnome-firmware" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		hints = { dnf = "gnome-firmware", pacman = "gnome-firmware", apt = "gnome-firmware" },
	},
	tags = { "c", "gtk", "firmware", "fwupd", "desktop", "gnome" },
	sources = {
		{
			url = "https://gitlab.gnome.org/World/gnome-firmware/-/archive/"
				.. version
				.. "/gnome-firmware-"
				.. version
				.. ".tar.gz",
			sha512 = sha512,
		},
		{ path = "patches/0001-do-not-install-a-cancelled-release.patch" },
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/help2man",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@main/appstream",
					"zoi:@main/desktop-file-utils",
					"zoi:@main/fwupd:dev",
					"zoi:@main/gdk-pixbuf2:dev",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gnome/libadwaita:dev",
					"zoi:@main/libxmlb:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/hicolor-icon-theme",
			-- logind, which restarts or shuts down for an update.
			"zoi:@core/systemd",
			"zoi:@main/dconf",
			-- libfwupd and the daemon.
			"zoi:@main/fwupd",
			"zoi:@main/gdk-pixbuf2",
			"zoi:@main/gnome/gtk4",
			"zoi:@main/gnome/libadwaita",
			"zoi:@main/libxmlb",
		},
	},
})

local src = "gnome-firmware-" .. version

function prepare()
	once.run("prepared", function()
		sh.run(
			[[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/0001-do-not-install-a-cancelled-release.patch"]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dsystemd=true",
			"-Dconsolekit=false",
			"-Delogind=false",
			"-Dman=true",
			"-Ddevel=false",
		})
		meson.compile("build")
	end)
end

function package()
	meson.install("build")
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's only test (the MetaInfo check), then the staged files:
	-- what the Software Center shows (name, icon, MetaInfo) included.
	meson.test("build")
	sh.run([[
		bin="$ROOT/usr/bin/gnome-firmware"
		"$bin" --help | grep -e --verbose
		readelf -d "$bin" | grep -F libfwupd.so.3
		readelf -d "$bin" | grep -F libadwaita-1
		entry="$ROOT/usr/share/applications/org.gnome.Firmware.desktop"
		desktop-file-validate "$entry"
		grep -x 'Name=Firmware' "$entry"
		grep -x 'Icon=org.gnome.Firmware' "$entry"
		grep -x 'NoDisplay=false' "$entry"
		test -s "$ROOT/usr/share/icons/hicolor/scalable/apps/org.gnome.Firmware.svg"
		test -s "$ROOT/usr/share/icons/hicolor/symbolic/apps/org.gnome.Firmware-symbolic.svg"
		info="$ROOT/usr/share/metainfo/org.gnome.Firmware.metainfo.xml"
		appstreamcli validate --no-net --explain "$info"
		grep -F '>org.gnome.Firmware.desktop</launchable>' "$info"
		grep -x 'Exec=/usr/bin/gnome-firmware --gapplication-service' \
			"$ROOT/usr/share/dbus-1/services/org.gnome.Firmware.service"
		glib-compile-schemas --strict --dry-run "$ROOT/usr/share/glib-2.0/schemas"
		test -f "$ROOT/usr/share/man/man1/gnome-firmware.1"
		test -s "$ROOT/usr/share/locale/de/LC_MESSAGES/gnome-firmware.mo"
	]])
	return true
end
