local version = ZOI.VERSION or "2.8.2"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitLab's archive of the 2.8.2 tag (upstream publishes no other tarball and
-- signs nothing; Arch Linux builds the git tag). The hash matches Alpine
-- Linux's APKBUILD (sha512).
local sha512 =
	"2499fc50803addca4415d18f37795d8193c4f20058c73544ca934df4c613e18d3c8006e0d8b750d7156d81cba22eab23932b75b5659b2e1dee7eaf11d00750b4"

-- The geolocation D-Bus service (GNOME's location services, KDE's
-- night light and weather, the location portal), as Arch Linux builds it:
-- every source (Wi-Fi through the configured web service, 3G, CDMA and
-- modem GPS through ModemManager, network NMEA through Avahi, compass
-- through iio-sensor-proxy), libgeoclue with its GObject introspection data
-- and Vala API, the gtk-doc reference and the notification demo agent
-- (libnotify; no GTK), running as the locked geoclue system user (Arch's
-- patch, patches/). Split into:
--   main: the service, libgeoclue-2.so.0, its typelib, the demo agent and
--         the unit, D-Bus, sysusers and tmpfiles files
--   dev:  libgeoclue's headers, .so link, pkg-config files, GIR and Vala API
--   docs: the API reference
-- The geoclue user comes from usr/lib/sysusers.d/geoclue-sysusers.conf and
-- its home /var/lib/geoclue from usr/lib/tmpfiles.d/geoclue.conf (as Arch
-- Linux).

metadata({
	name = "geoclue",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Modular geoinformation service built on D-Bus",
	website = "https://gitlab.freedesktop.org/geoclue/geoclue/-/wikis/home",
	git = "https://gitlab.freedesktop.org/geoclue/geoclue",
	-- The service GPL-2.0-or-later, libgeoclue LGPL-2.1-or-later.
	license = "GPL-2.0-or-later AND LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Zeeshan Ali, Teemu Ikonen and the GeoClue contributors",
		website = "https://gitlab.freedesktop.org/geoclue/geoclue",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libgeoclue-2.so" },
		dev = {},
		docs = {},
	},
	sub_backup = {
		main = { "${usrroot}/etc/geoclue/geoclue.conf" },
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
			libs = { "libgeoclue-2.so.0" },
			hints = { dnf = "geoclue2", pacman = "geoclue", apt = "geoclue-2.0" },
		},
	},
	tags = { "c", "daemon", "dbus", "geolocation", "library" },
	sources = {
		{
			-- GitLab there may send the archive with another compression, which
			-- fails the hash; Gentoo keeps the original.
			url = {
				"https://gitlab.freedesktop.org/geoclue/geoclue/-/archive/"
					.. version
					.. "/geoclue-"
					.. version
					.. ".tar.bz2",
				"https://distfiles.gentoo.org/distfiles/f8/geoclue-" .. version .. ".tar.bz2",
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
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/gtk-doc",
					"zoi:@core/json-glib:dev",
					"zoi:@core/meson",
					"zoi:@core/modemmanager:libs",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/systemd",
					"zoi:@core/vala",
					"zoi:@main/avahi:dev",
					"zoi:@main/libnotify:dev",
					"zoi:@main/libsoup3:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/json-glib",
					"zoi:@core/modemmanager:libs",
					"zoi:@core/systemd",
					"zoi:@main/avahi",
					"zoi:@main/libsoup3",
				},
				optional = {
					"zoi:@main/libnotify:for the demo agent",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/geoclue",
				},
			},
			docs = {},
		},
	},
})

local src = "geoclue-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libgeoclue-2.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
	"usr/share/vala",
}
local docs_files = { "usr/share/gtk-doc" }

function prepare()
	once.run("patched", function()
		sh.run(
			[[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/0001-Lock-user-account.patch"]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Ddbus-srv-user=geoclue",
			"-Dgtk-doc=true",
			"-Ddemo-agent=true",
			"-Dintrospection=true",
			"-Dvapi=true",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	-- As Arch Linux: the geoclue user's home.
	sh.run([[
		install -d "$ROOT/usr/lib/tmpfiles.d"
		echo 'd /var/lib/geoclue 0755 geoclue geoclue' > "$ROOT/usr/lib/tmpfiles.d/geoclue.conf"
	]])
	if sub == "main" then
		files.remove(dev_files)
		files.remove(docs_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "docs" then
		files.keep(docs_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (as Arch Linux runs them), then the staged files.
		main = [[
			meson test -C build --print-errorlogs
			test -x "$ROOT/usr/lib/geoclue"
			test -x "$ROOT/usr/lib/geoclue-2.0/demos/agent"
			test -e "$ROOT/usr/lib/libgeoclue-2.so.0"
			readelf -d "$ROOT/usr/lib/geoclue" | grep -q 'libavahi'
			grep -qx 'u! geoclue - - /var/lib/geoclue' "$ROOT/usr/lib/sysusers.d/geoclue-sysusers.conf"
			test -f "$ROOT/usr/lib/tmpfiles.d/geoclue.conf"
			test -f "$ROOT/usr/lib/systemd/system/geoclue.service"
			test -f "$ROOT/etc/geoclue/geoclue.conf"
			test -s "$ROOT/usr/lib/girepository-1.0/Geoclue-2.0.typelib"
		]],
		dev = [[
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libgeoclue-2.0 geoclue-2.0
			test -s "$ROOT/usr/share/gir-1.0/Geoclue-2.0.gir"
		]],
		docs = [[test -d "$ROOT/usr/share/gtk-doc/html"]],
	}
	sh.run(checks[sub])
	return true
end
