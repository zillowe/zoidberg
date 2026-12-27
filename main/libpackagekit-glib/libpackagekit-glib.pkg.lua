local version = ZOI.VERSION or "1.4.1"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- PackageKit's release tarball; the hash matches Fedora's sources file
-- (sha512, PackageKit). Arch Linux builds the signed git tag; the tarball
-- itself is not signed.
local sha512 = "887eb44e45ecff556f14518870806bd352ff2657c5c3225e4ca8861aa5407b4e4aee0824802b3948b908e5e49e48ff13299de2bbd884cc03de9adb4a0890a6c4"

-- PackageKit's GLib client library, as Arch Linux's libpackagekit-glib
-- split of its packagekit pkgbase: libpackagekit-glib2 with its
-- introspection data and Vala API. GNOME Software's PackageKit plugin and
-- other GLib programs use it to talk to the org.freedesktop.PackageKit
-- D-Bus service, which on ZoiOS is Zoi's daemon zoid (core/zoi): the
-- PackageKit daemon, its backends and plugins are not shipped. The whole
-- tree is built with the dummy backend and everything not part of the
-- library or the command-line clients is dropped; PackageKit's GStreamer,
-- GTK and cron helpers are off.
--   main:  the library and its typelib
--   dev:   headers, .so link, pkg-config file, GIR and vapi
--   tools: the command-line clients: pkgcli, and the older pkcon and pkmon

metadata({
	name = "libpackagekit-glib",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "GLib library for accessing PackageKit",
	website = "https://www.freedesktop.org/software/PackageKit/",
	git = "https://github.com/PackageKit/PackageKit",
	license = "GPL-2.0-or-later AND LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Richard Hughes, Matthias Klumpp and the PackageKit contributors",
		website = "https://www.freedesktop.org/software/PackageKit/",
	},
	sub_packages = { "main", "dev", "tools" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		tools = { "pkcon", "pkgcli", "pkmon" },
	},
	sub_provides = {
		main = { "libpackagekit-glib2.so" },
		dev = {},
		tools = {},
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
			libs = { "libpackagekit-glib2.so.18" },
			hints = { dnf = "PackageKit-glib", pacman = "libpackagekit-glib", apt = "libpackagekit-glib2-18" },
		},
	},
	tags = { "c", "library", "packagekit", "dbus", "glib" },
	sources = {
		{
			url = "https://www.freedesktop.org/software/PackageKit/releases/PackageKit-" .. version .. ".tar.xz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- The manual pages.
					"zoi:@core/docbook-xml",
					"zoi:@core/docbook-xsl",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/jansson",
					"zoi:@core/libxslt",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/polkit",
					"zoi:@core/python",
					"zoi:@core/sqlite",
					"zoi:@core/systemd",
					"zoi:@core/vala",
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
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/libpackagekit-glib",
				},
			},
			tools = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/jansson",
					"zoi:@main/libpackagekit-glib",
				},
			},
		},
	},
})

local src = "PackageKit-" .. version
local lib_files = {
	"usr/lib/libpackagekit-glib2.so.*",
	"usr/lib/girepository-1.0",
}
local dev_files = {
	"usr/include",
	"usr/lib/libpackagekit-glib2.so",
	"usr/lib/pkgconfig/packagekit-glib2.pc",
	"usr/share/gir-1.0",
	"usr/share/vala",
}
local tool_files = {
	"usr/bin/pkcon",
	"usr/bin/pkgcli",
	"usr/bin/pkmon",
	"usr/share/locale",
	"usr/share/man/man1",
}

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dpackaging_backend=dummy",
			"-Dsystemd=true",
			"-Doffline_update=false",
			"-Ddaemon_tests=false",
			"-Dgobject_introspection=true",
			"-Dbash_completion=false",
			"-Dbash_command_not_found=false",
			"-Dgstreamer_plugin=false",
			"-Dgtk_module=false",
			"-Dcron=false",
			"-Dpython_backend=false",
			"-Dlegacy_tools=true",
			"-Dman_pages=true",
			"-Dgtk_doc=false",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.keep(lib_files)
	elseif sub == "tools" then
		files.keep(tool_files)
	else
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged library and typelib; the daemon is not shipped.
		main = [[
			test -e "$ROOT/usr/lib/libpackagekit-glib2.so.18"
			test -s "$ROOT/usr/lib/girepository-1.0/PackageKitGlib-1.0.typelib"
			if test -e "$ROOT/usr/lib/packagekitd" || test -e "$ROOT/usr/bin/pkcon"; then
				exit 1
			fi
		]],
		dev = [[
			test -f "$ROOT/usr/include/packagekit/packagekit-glib2/packagekit.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion packagekit-glib2)" = "$VER"
			ls "$ROOT"/usr/share/vala/vapi/packagekit-glib2.vapi >/dev/null
		]],
		-- Both clients print their version without the D-Bus service.
		tools = [[
			export LD_LIBRARY_PATH="$PWD/build/lib"
			"$ROOT/usr/bin/pkcon" --version | grep -qF "$VER"
			"$ROOT/usr/bin/pkgcli" --version | grep -qF "$VER"
			test -x "$ROOT/usr/bin/pkmon"
			for page in pkcon pkgcli pkmon; do
				ls "$ROOT/usr/share/man/man1/$page.1"* >/dev/null
			done
			test ! -e "$ROOT/usr/lib/packagekitd"
		]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
