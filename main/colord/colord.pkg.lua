local version = ZOI.VERSION or "1.4.8"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Alpine Linux's APKBUILD and
-- Fedora's sources file (sha512), and the tarball is checked against its
-- signature with the key Arch Linux lists for the git tag it builds.
local sha512 =
	"5e9a3b9ee93ca86a0467630905190cf9659f659ae6e7917c75df307793b8a78e80f598ee873e5b1070ead1c683780bb22b82410746aff41f50f801aa10e71018"
-- Richard Hughes, who signs the releases (listed by Arch Linux).
local signing_keys = { "163EB50119225DB3DF8F49EA17ACBA8DFA970E17" }

-- The colour management daemon (GNOME Settings' Color panel, KDE's
-- colord-kde, CUPS colour profiles), built and split as Arch Linux's colord
-- packages: the daemon as the locked colord user (Arch's patch, patches/),
-- the libcolordcompat library, SANE scanner support, GObject introspection
-- data, the Vala API, the gtk-doc reference, the manual pages and the bash
-- completion:
--   main: colord, colormgr, the sensor drivers, libcolorhug, the standard
--         profiles, units, udev rules, D-Bus, polkit, sysusers and tmpfiles
--         files
--   libs: libcolord.so.2, libcolordcompat.so and the typelib (Arch's
--         libcolord)
--   dev:  the headers, .so links, pkg-config files, GIR and Vala API (in
--         Arch's libcolord and colord)
--   sane: colord-sane and the SANE sensor plugin (Arch's colord-sane)
--   docs: the API reference (Arch's colord-docs)
-- Difference from Arch Linux: the print profiles (-Dprint_profiles=false)
-- are not made: they need ArgyllCMS's colprof, which Zoidberg does not
-- have.

-- First build: while true, the build goes without @main/sane (no SANE
-- scanner support and no sane sub-package, -Dsane=false): @main/sane
-- needs this package through its dependencies, a cycle among packages
-- never published before.
-- The dependencies only the full build has are wrapped in
-- full_build_only(...), last in their lists. Set false after the first
-- publish (history rewrite second pass).
local first_build = false

-- Its arguments, or nothing while first_build is true.
local function full_build_only(...)
	if first_build then
		return
	end
	return ...
end

metadata({
	name = "colord",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "System daemon for managing color devices",
	website = "https://www.freedesktop.org/software/colord/",
	git = "https://github.com/hughsie/colord",
	-- The daemon GPL-2.0-or-later, libcolord LGPL-2.1-or-later.
	license = "GPL-2.0-or-later AND LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Richard Hughes and the colord contributors",
		website = "https://www.freedesktop.org/software/colord/",
	},
	sub_packages = { "main", "libs", "dev", "docs", full_build_only("sane") },
	main_subs = { "main" },
	sub_bins = {
		main = { "colormgr", "cd-create-profile", "cd-fix-profile", "cd-it8" },
		libs = {},
		dev = {},
		sane = full_build_only({}),
		docs = {},
	},
	sub_provides = {
		main = { "libcolorhug.so" },
		libs = { "libcolord.so" },
		dev = {},
		sane = full_build_only({}),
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
			commands = { "colormgr" },
			hints = { dnf = "colord", pacman = "colord", apt = "colord" },
		},
		libs = {
			libs = { "libcolord.so.2" },
			hints = { dnf = "colord-libs", pacman = "libcolord", apt = "libcolord2" },
		},
	},
	tags = { "c", "daemon", "dbus", "color", "library" },
	sources = {
		{
			url = "https://www.freedesktop.org/software/colord/releases/colord-" .. version .. ".tar.xz",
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
					"zoi:@core/bash-completion",
					"zoi:@core/dbus",
					"zoi:@core/docbook/xsl",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/gtk-doc",
					"zoi:@core/lcms2:dev",
					"zoi:@core/libgudev",
					"zoi:@core/libxslt",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/polkit",
					"zoi:@core/sqlite",
					"zoi:@core/systemd",
					"zoi:@core/systemd:libs",
					"zoi:@core/vala",
					"zoi:@main/libgusb:dev",
					-- upstream's tests look up content types
					"zoi:@main/shared-mime-info",
					full_build_only("zoi:@main/sane:dev"),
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
					"zoi:@core/lcms2",
					"zoi:@core/libgudev",
					"zoi:@core/polkit",
					"zoi:@core/sqlite",
					"zoi:@core/systemd",
					"zoi:@core/systemd:libs",
					"zoi:@main/colord:libs",
					"zoi:@main/dconf",
					"zoi:@main/libgusb",
					"zoi:@main/shared-mime-info",
				},
				-- No sane sub-package on the first build. (The whole
				-- group: an empty list would not be a list.)
				optional = full_build_only({
					"zoi:@main/colord:sane:for scanner support",
				}),
			},
			libs = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/lcms2",
					"zoi:@core/systemd:libs",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@core/lcms2:dev",
					"zoi:@main/colord",
					"zoi:@main/colord:libs",
					-- Its .pc files require these.
					"zoi:@main/libgusb:dev",
				},
			},
			sane = full_build_only({
				required = {
					"zoi:@core/dbus",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libgudev",
					"zoi:@main/colord",
					"zoi:@main/colord:libs",
					"zoi:@main/sane",
				},
			}),
			docs = {},
		},
	},
})

local src = "colord-" .. version
local split = {
	libs = {
		"usr/lib/libcolord.so.*",
		"usr/lib/libcolordcompat.so",
		"usr/lib/girepository-1.0/Colord-1.0.typelib",
	},
	dev = {
		"usr/include",
		"usr/lib/libcolord.so",
		"usr/lib/libcolorhug.so",
		"usr/lib/pkgconfig",
		"usr/share/gir-1.0",
		"usr/share/vala",
	},
	-- (no sane sub-package on the first build)
	sane = full_build_only({ "usr/lib/colord-sane", "usr/lib/colord-plugins/libcolord_sensor_sane.so" }),
	docs = { "usr/share/gtk-doc" },
}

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
			"-Ddaemon_user=colord",
			"-Dlibcolordcompat=true",
			"-Dprint_profiles=false",
			first_build and "-Dsane=false" or "-Dsane=true",
			"-Dvapi=true",
			"-Dman=true",
			"-Ddocs=true",
			"-Dbash_completion=true",
			"-Dinstalled_tests=false",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		for _, paths in pairs(split) do
			files.remove(paths)
		end
	else
		files.keep(split[sub])
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (as Arch Linux runs them), then the staged files.
		main = [[
			# They look up a monitor's vendor and content types; the databases
			# come from install hooks, which do not run here.
			test -s /etc/udev/hwdb.bin || systemd-hwdb update
			test -s /usr/share/mime/mime.cache ||
				PKGSYSTEM_ENABLE_FSYNC=0 update-mime-database /usr/share/mime
			meson test -C build --print-errorlogs
			test -x "$ROOT/usr/lib/colord"
			test -x "$ROOT/usr/bin/colormgr"
			grep -q "^u! colord " "$ROOT"/usr/lib/sysusers.d/*.conf
			test -f "$ROOT/usr/lib/systemd/system/colord.service"
			test -f "$ROOT/usr/share/dbus-1/system.d/org.freedesktop.ColorManager.conf"
			ls "$ROOT"/usr/share/color/icc/colord/*.icc >/dev/null
			ls "$ROOT"/usr/share/man/man1/colormgr.1* >/dev/null
		]],
		libs = [[
			test -e "$ROOT/usr/lib/libcolord.so.2"
			test -s "$ROOT/usr/lib/girepository-1.0/Colord-1.0.typelib"
		]],
		dev = [[
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" colord
			test -s "$ROOT/usr/share/gir-1.0/Colord-1.0.gir"
			test -f "$ROOT/usr/share/vala/vapi/colord.vapi"
		]],
		sane = [[
			test -x "$ROOT/usr/lib/colord-sane"
			readelf -d "$ROOT/usr/lib/colord-sane" | grep -q 'libsane'
		]],
		docs = [[test -d "$ROOT/usr/share/gtk-doc/html/colord"]],
	}
	sh.run(checks[sub])
	return true
end
