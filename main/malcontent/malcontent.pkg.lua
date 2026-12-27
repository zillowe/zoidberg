local version = ZOI.VERSION or "0.14.0"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (with the gvdb subproject in it); the hash
-- matches Alpine Linux's APKBUILD and Fedora's sources file (sha512). The
-- tarball is not signed (Arch Linux builds the git tag).
local sha512 =
	"e1b7d1d5895b37dce0662ac4e01d1a8dc726a32361c159ae41b4338e06c0920f6a5d14ad7df9a5d98e5ac6e648d06017ccbb2100896cbe11446733d5ba1e449d"
-- tinycdb, which malcontent's web filter and NSS module link statically as
-- a Meson subproject (its wrap file pins the same tarball by SHA-256);
-- the hash matches Alpine Linux's APKBUILD and Fedora's sources file.
local tinycdb_version = "0.81"
local tinycdb_sha512 =
	"56d0422700835d7b0460c32c41e6d5f30b8b833cefea775eb7f2b5592d744942c1109eac1501421b02f196d15e551111bb2accc71f2fd32ef4b8d658c635340e"

-- Parental controls (application filters, session time limits and web
-- filtering) as Arch Linux builds them. Built: libmalcontent with its
-- introspection data, the GTK 4 and libadwaita user interface
-- (libmalcontent-ui, which GNOME Settings and GNOME Initial Setup embed,
-- with its introspection data, and the malcontent-control program; app
-- filters list Flatpak applications through AppStream), the malcontent-client tool, the timer and
-- web filtering daemons (libgsystemservice, @main/libgsystemservice, and
-- libsoup), the PAM and NSS modules, the AccountsService and polkit data,
-- the user help (Mallard, through itstool), the manual pages, the API
-- reference (gi-docgen) and the translations, with Arch Linux's patch
-- linking libgcc statically into the NSS module (patches/0001).
-- Split as Arch Linux splits it (Arch's package names in brackets):
--   main:          the tools, daemons, modules and data [malcontent]
--   libmalcontent: the library and its typelib [libmalcontent]
--   ui:            libmalcontent-ui, its typelib and malcontent-control
--                  (Arch keeps them in malcontent)
--   dev:           headers, .so links, pkg-config files and GIRs (Arch
--                  keeps them in libmalcontent and malcontent)
--   docs:          the API reference [malcontent-docs]
-- Upstream's tests run in test() without the lint suite, as Arch Linux's
-- check() runs them (they need libglib-testing, @main/libglib-testing,
-- and python-dbusmock).
-- The daemons' users come from usr/lib/sysusers.d (systemd's hooks).

metadata({
	name = "malcontent",
	repo = "main",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "Parental control support for applications",
	website = "https://gitlab.freedesktop.org/pwithnall/malcontent",
	git = "https://gitlab.freedesktop.org/pwithnall/malcontent",
	license = "LGPL-2.1-or-later AND GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Philip Withnall and the malcontent contributors",
		website = "https://gitlab.freedesktop.org/pwithnall/malcontent",
	},
	sub_packages = { "main", "libmalcontent", "ui", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "malcontent-client" },
		libmalcontent = {},
		ui = { "malcontent-control" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = {},
		libmalcontent = { "libmalcontent-0.so" },
		ui = { "libmalcontent-ui-1.so" },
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
			commands = { "malcontent-client" },
			hints = { dnf = "malcontent", pacman = "malcontent", apt = "malcontent" },
		},
		libmalcontent = {
			libs = { "libmalcontent-0.so.0" },
			hints = { dnf = "malcontent-libs", pacman = "libmalcontent", apt = "libmalcontent-0-0" },
		},
		ui = {
			commands = { "malcontent-control" },
			libs = { "libmalcontent-ui-1.so.1" },
			hints = { dnf = "malcontent-control", pacman = "malcontent", apt = "malcontent-gui" },
		},
	},
	tags = { "c", "parental-controls", "desktop", "pam", "dbus" },
	sources = {
		{
			url = "https://tecnocode.co.uk/downloads/malcontent/malcontent-" .. version .. ".tar.xz",
			sha512 = sha512,
		},
		{
			-- Upstream's server does not always answer; Fedora has the file.
			url = {
				"https://src.fedoraproject.org/repo/pkgs/rpms/malcontent/tinycdb-"
					.. tinycdb_version
					.. ".tar.gz/sha512/"
					.. tinycdb_sha512
					.. "/tinycdb-"
					.. tinycdb_version
					.. ".tar.gz",
				"https://www.corpit.ru/mjt/tinycdb/tinycdb-" .. tinycdb_version .. ".tar.gz",
			},
			sha512 = tinycdb_sha512,
			extract = false,
		},
		{ path = "patches/0001-meson-Statically-link-against-libgcc.patch" },
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/dbus",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/gi-docgen",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					-- The user help (Mallard pages translated with itstool).
					"zoi:@core/itstool",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pam",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/polkit",
					"zoi:@core/python",
					"zoi:@core/python/packaging",
					"zoi:@core/systemd",
					"zoi:@main/accountsservice:dev",
					-- The user interface.
					"zoi:@core/json-glib:dev",
					"zoi:@main/appstream:dev",
					"zoi:@main/flatpak:dev",
					"zoi:@main/gnome/gnome-desktop:dev",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gnome/libadwaita:dev",
					"zoi:@main/libgsystemservice:dev",
					"zoi:@main/libsoup3:dev",
					-- The test suite.
					"zoi:@main/libglib-testing:dev",
					"zoi:@main/python/dbus-python",
					"zoi:@main/python/pygobject",
					"zoi:@main/python/python-dbusmock",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/dbus",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/pam",
					"zoi:@core/polkit",
					"zoi:@core/python",
					"zoi:@core/systemd",
					"zoi:@main/accountsservice",
					-- As Arch Linux: malcontent-client checks Flatpak
					-- applications' filters.
					"zoi:@main/flatpak",
					"zoi:@main/libgsystemservice",
					"zoi:@main/libsoup3",
					"zoi:@main/malcontent:libmalcontent",
					"zoi:@main/python/pygobject",
				},
			},
			libmalcontent = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@main/accountsservice",
				},
			},
			ui = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/hicolor-icon-theme",
					"zoi:@core/json-glib",
					"zoi:@core/polkit",
					"zoi:@main/accountsservice",
					"zoi:@main/appstream",
					"zoi:@main/flatpak",
					"zoi:@main/gnome/gnome-desktop",
					"zoi:@main/gnome/gtk4",
					"zoi:@main/gnome/libadwaita",
					"zoi:@main/malcontent",
					"zoi:@main/malcontent:libmalcontent",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/accountsservice:dev",
					"zoi:@main/malcontent:libmalcontent",
					"zoi:@main/malcontent:ui",
				},
			},
			docs = {},
		},
	},
})

local src = "malcontent-" .. version
local lib_files = {
	"usr/lib/libmalcontent-0.so.*",
	"usr/lib/girepository-1.0/Malcontent-0.typelib",
}
local ui_files = {
	"usr/bin/malcontent-control",
	"usr/lib/libmalcontent-ui-1.so.*",
	"usr/lib/girepository-1.0/MalcontentUi-1.typelib",
	"usr/share/applications/org.freedesktop.MalcontentControl.desktop",
	"usr/share/dbus-1/services/org.freedesktop.MalcontentControl.service",
	"usr/share/icons/hicolor/*/apps/org.freedesktop.MalcontentControl*",
	"usr/share/metainfo/org.freedesktop.MalcontentControl.metainfo.xml",
	"usr/share/polkit-1/actions/org.freedesktop.MalcontentControl.policy",
}
local dev_files = {
	"usr/include/malcontent-0",
	"usr/include/malcontent-ui-1",
	"usr/lib/libmalcontent-0.so",
	"usr/lib/libmalcontent-ui-1.so",
	"usr/lib/pkgconfig/malcontent-0.pc",
	"usr/lib/pkgconfig/malcontent-ui-1.pc",
	"usr/share/gir-1.0/Malcontent-0.gir",
	"usr/share/gir-1.0/MalcontentUi-1.gir",
}
local docs_files = { "usr/share/doc" }

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			patch -Np1 -i ../0001-meson-Statically-link-against-libgcc.patch
			# The tinycdb subproject from the declared source, not a
			# download (its wrap file checks the tarball's SHA-256).
			mkdir -p subprojects/packagecache
			cp ../tinycdb-"$TINYCDB".tar.gz subprojects/packagecache/
		]],
			{ SRC = src, TINYCDB = tinycdb_version }
		)
	end)
end

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dui=enabled",
			"-Duse_system_libmalcontent=false",
			"-Dinstalled_tests=false",
			"-Dprivileged_group=wheel",
			"-Dpamlibdir=/usr/lib/security",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.remove(lib_files)
		files.remove(ui_files)
		files.remove(dev_files)
		files.remove(docs_files)
	elseif sub == "libmalcontent" then
		files.keep(lib_files)
	elseif sub == "ui" then
		files.keep(ui_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "docs" then
		files.keep(docs_files)
	end

	-- COPYING is a link to the first.
	zlicense(src .. "/LICENSES/LGPL-2.1-or-later.txt")
	zlicense(src .. "/LICENSES/GPL-2.0-or-later.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests without the lint suite (as Arch Linux's
		-- check()), then the staged files.
		main = [[
			# The tests compare systemd-analyze's emoji, off without a terminal,
			# and gi-docgen looks for the first library's GIR in the system.
			mkdir -p gir-data/gir-1.0
			cp build/libmalcontent/Malcontent-0.gir gir-data/gir-1.0/
			SYSTEMD_EMOJI=1 XDG_DATA_DIRS="$PWD/gir-data:/usr/local/share:/usr/share" \
				meson test -C build --no-suite lint --print-errorlogs
			test -x "$ROOT/usr/bin/malcontent-client"
			for d in malcontent-timerd malcontent-webd malcontent-webd-update \
				malcontent-timer-extension-agent; do
				test -x "$ROOT/usr/lib/$d"
			done
			test -e "$ROOT/usr/lib/security/pam_malcontent.so"
			test -e "$ROOT/usr/lib/libnss_malcontent.so.2"
			if readelf -d "$ROOT/usr/lib/libnss_malcontent.so.2" | grep -q 'libgcc_s'; then
				exit 1
			fi
			ls "$ROOT"/usr/share/polkit-1/actions/*.policy >/dev/null
			ls "$ROOT"/usr/lib/sysusers.d/malcontent-*.conf >/dev/null
			ls "$ROOT"/usr/share/man/man8/malcontent-client.8* >/dev/null
		]],
		libmalcontent = [[
			test -e "$ROOT/usr/lib/libmalcontent-0.so.0"
			test -s "$ROOT/usr/lib/girepository-1.0/Malcontent-0.typelib"
		]],
		ui = [[
			test -x "$ROOT/usr/bin/malcontent-control"
			test -e "$ROOT/usr/lib/libmalcontent-ui-1.so.1"
			test -s "$ROOT/usr/lib/girepository-1.0/MalcontentUi-1.typelib"
			readelf -d "$ROOT/usr/lib/libmalcontent-ui-1.so.1" | grep -q 'libadwaita-1'
			test -f "$ROOT/usr/share/applications/org.freedesktop.MalcontentControl.desktop"
			test -f "$ROOT/usr/share/polkit-1/actions/org.freedesktop.MalcontentControl.policy"
		]],
		dev = [[
			test -f "$ROOT/usr/include/malcontent-0/libmalcontent/malcontent.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion malcontent-0)" = "$VER"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion malcontent-ui-1)" = "$VER"
			test -s "$ROOT/usr/share/gir-1.0/Malcontent-0.gir"
		]],
		docs = [[find "$ROOT/usr/share/doc" -name index.html | grep -q .]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
