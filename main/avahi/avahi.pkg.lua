local version = ZOI.VERSION or "0.9rc5"
-- The upstream tag of a version: 0.9rc5 is tagged v0.9-rc5 (Arch Linux
-- writes the version the same way).
local tag = version:gsub("(%d)(%a)", "%1-%2")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the v0.9-rc5 tag (Arch Linux builds the same tag from
-- git; upstream signs nothing). The hash matches Alpine Linux's APKBUILD
-- (sha512).
local sha512 =
	"8afe102be275b9714a920c5bd31ea7e317c54574385ff38cac8ffbb9bf5cbdd0110a2df8439aefdffb4711c257f86494517b1dd27da3a5d5ff623808634b523d"

-- The mDNS/DNS-SD (Zeroconf, Bonjour) stack: printer and scanner discovery
-- (CUPS, SANE), network shares (gvfs, KDE's kdnssd), geoclue's NMEA source.
-- Built as Arch Linux builds it, with Arch's install fixes (patches/: the
-- example services go to the documentation, the dns_sd.h compatibility
-- link), autoipd, the libdns_sd compatibility library, GObject
-- introspection data, the Python bindings, the manual pages (xmltoman), the
-- avahi user from sysusers and the network group allowed to change the
-- daemon's settings. Split into:
--   main:   avahi-daemon, avahi-autoipd, avahi-dnsconfd, the avahi-browse,
--           avahi-publish, avahi-resolve and avahi-set tools, the libraries
--           and their typelibs
--   dev:    the headers, .so links, pkg-config files and GIR
--   python: the avahi Python module (D-Bus bindings, Arch's optional
--           python-dbus)
--   gtk:    the GTK 3 user interfaces, as Arch's avahi-gtk: avahi-discover,
--           avahi-discover-standalone, bssh, bvnc and bshell, and
--           libavahi-ui-gtk3 with its header and pkg-config file
--   bookmarks: avahi-bookmarks (PyGObject), as Arch's avahi-bookmarks;
--           its built-in web server (the default mode) needs Twisted,
--           optional as in Arch Linux (without it, it runs as a CGI
--           script with -c)
--   docs:   the Doxygen API reference (HTML, with Graphviz diagrams)
-- Differences from Arch Linux:
-- - The API reference is built (make doxygen-run) and shipped: Arch Linux
--   configures it but never builds or installs it.
-- The daemon runs as the avahi user (usr/lib/sysusers.d/avahi.conf,
-- created by systemd's hook).

-- First build: while true, the build goes without @main/gnome/gtk3 (no
-- libavahi-ui-gtk3, bssh, bvnc, bshell or avahi-discover-standalone,
-- --disable-gtk3: the gtk sub-package has only avahi-discover, its
-- desktop file and manual page and ServiceTypeDatabase.py). GTK 3 needs
-- this package through its print dialog (@main/cups), a cycle among
-- packages never published before.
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
	name = "avahi",
	repo = "main",
	version = version,
	revision = "6",
	debug = { sub_package = true },
	description = "Service discovery for Linux using mDNS/DNS-SD (compatible with Bonjour)",
	long_description = "Finds the printers, shared folders and other services on the local network, and announces those of this computer. The graphical browser lists all that were found.",
	categories = { "system", "internet" },
	website = "https://avahi.org/",
	git = "https://github.com/avahi/avahi",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Lennart Poettering, Trent Lloyd and the Avahi contributors",
		website = "https://avahi.org/",
	},
	sub_packages = { "main", "dev", "python", "gtk", "bookmarks", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {
			"avahi-browse",
			"avahi-browse-domains",
			"avahi-publish",
			"avahi-publish-address",
			"avahi-publish-service",
			"avahi-resolve",
			"avahi-resolve-address",
			"avahi-resolve-host-name",
			"avahi-set-host-name",
		},
		dev = {},
		python = {},
		gtk = { "avahi-discover", "avahi-discover-standalone", "bshell", "bssh", "bvnc" },
		bookmarks = { "avahi-bookmarks" },
		docs = {},
	},
	sub_provides = {
		main = {
			"libavahi-client.so",
			"libavahi-common.so",
			"libavahi-core.so",
			"libavahi-glib.so",
			"libavahi-gobject.so",
			"libavahi-libevent.so",
			"libdns_sd.so",
		},
		dev = {},
		python = {},
		gtk = { "libavahi-ui-gtk3.so" },
		bookmarks = {},
		docs = {},
	},
	sub_backup = {
		main = {
			"${usrroot}/etc/avahi/hosts",
			"${usrroot}/etc/avahi/avahi-daemon.conf",
			"${usrroot}/etc/avahi/avahi-autoipd.action",
			"${usrroot}/etc/avahi/avahi-dnsconfd.action",
		},
		dev = {},
		python = {},
		gtk = {},
		bookmarks = {},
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
			libs = { "libavahi-client.so.3", "libavahi-common.so.3", "libavahi-glib.so.1" },
			commands = { "avahi-browse" },
			hints = { dnf = "avahi", pacman = "avahi", apt = "avahi-daemon" },
		},
		gtk = {
			libs = { "libavahi-ui-gtk3.so.0" },
			commands = { "bssh", "avahi-discover" },
			hints = { dnf = "avahi-ui-tools", pacman = "avahi-gtk", apt = "avahi-ui-utils" },
		},
	},
	tags = { "c", "daemon", "dbus", "network", "zeroconf", "mdns", "library" },
	sources = {
		{
			url = "https://github.com/avahi/avahi/archive/refs/tags/v" .. tag .. ".tar.gz",
			name = "avahi-" .. tag .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/dbus",
					"zoi:@core/expat",
					"zoi:@core/gcc",
					"zoi:@core/gdbm",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/libcap",
					"zoi:@core/libdaemon",
					"zoi:@core/libevent",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/systemd",
					"zoi:@core/systemd:libs",
					"zoi:@main/python/dbus-python",
					"zoi:@main/python/pygobject",
					-- The manual pages.
					"zoi:@main/xmltoman",
					-- The API reference and its diagrams.
					"zoi:@core/doxygen",
					"zoi:@main/graphviz",
					-- The GTK 3 user interfaces.
					full_build_only("zoi:@main/gnome/gtk3:dev"),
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
					"zoi:@core/expat",
					"zoi:@core/gdbm",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libcap",
					"zoi:@core/libdaemon",
					"zoi:@core/libevent",
					"zoi:@core/systemd",
					"zoi:@core/systemd:libs",
				},
				optional = {
					"zoi:@main/nss-mdns:to resolve .local host names",
					"zoi:@main/avahi:python:for the Python bindings",
					"zoi:@main/avahi:gtk:avahi-discover, bssh, bvnc and the GTK 3 UI library",
					"zoi:@main/avahi:bookmarks:avahi-bookmarks",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/avahi",
				},
			},
			python = {
				required = {
					"zoi:@core/python",
					"zoi:@main/avahi",
					"zoi:@main/python/dbus-python",
				},
			},
			gtk = {
				required = {
					"zoi:@core/gdbm",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/python",
					"zoi:@main/avahi",
					"zoi:@main/avahi:python",
					"zoi:@main/python/dbus-python",
					"zoi:@main/python/pygobject",
					full_build_only("zoi:@main/gnome/gtk3"),
				},
			},
			bookmarks = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/python",
					"zoi:@main/avahi",
					"zoi:@main/avahi:python",
					"zoi:@main/python/dbus-python",
					"zoi:@main/python/pygobject",
				},
				optional = {
					"zoi:@core/python/twisted:built-in web server (default mode, not -c)",
				},
			},
			docs = {},
		},
	},
	test = {
		required = {
			"zoi:@core/python/twisted",
		},
	},
})

service({
	units = {
		systemd = { "avahi-daemon.socket", "avahi-daemon.service" },
	},
})

local src = "avahi-" .. tag
local dev_files = {
	"usr/include",
	"usr/lib/libavahi-client.so",
	"usr/lib/libavahi-common.so",
	"usr/lib/libavahi-core.so",
	"usr/lib/libavahi-glib.so",
	"usr/lib/libavahi-gobject.so",
	"usr/lib/libavahi-libevent.so",
	"usr/lib/libdns_sd.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
}
local python_files = { "usr/lib/python*" }
-- Picked as Arch Linux picks avahi-gtk and avahi-bookmarks.
local gtk_files = {
	"usr/bin/avahi-discover",
	"usr/lib/python*/site-packages/avahi/ServiceTypeDatabase.py",
	"usr/share/applications",
	"usr/share/man/man1/avahi-discover.1*",
	-- Built with GTK 3 only (not on the first build).
	full_build_only(
		"usr/bin/avahi-discover-standalone",
		"usr/bin/bshell",
		"usr/bin/bssh",
		"usr/bin/bvnc",
		"usr/include/avahi-ui",
		"usr/lib/libavahi-ui-gtk3.*",
		"usr/lib/pkgconfig/avahi-ui-gtk3.pc",
		"usr/share/avahi/interfaces",
		"usr/share/man/man1/bshell.1*",
		"usr/share/man/man1/bssh.1*",
		"usr/share/man/man1/bvnc.1*"
	),
}
local bookmarks_files = {
	"usr/bin/avahi-bookmarks",
	"usr/share/man/man1/avahi-bookmarks.1*",
}
local docs_files = { "usr/share/doc/avahi/html" }

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/0001-HACK-Install-fixes.patch"
			cd "$SRC" && NOCONFIGURE=1 ./autogen.sh
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		sh.run(
			[[
			cd "$SRC"
			./configure \
				--prefix=/usr \
				--sysconfdir=/etc \
				--localstatedir=/var \
				--sbindir=/usr/bin \
				--runstatedir=/run \
				--disable-static \
				--disable-mono \
				--disable-monodoc \
				--disable-qt3 \
				--disable-qt4 \
				--disable-qt5 \
				--disable-gtk \
				"$GTK3" \
				--enable-pygobject \
				--enable-doxygen-doc \
				--enable-doxygen-dot \
				--enable-python \
				--enable-python-dbus \
				--enable-introspection \
				--enable-compat-libdns_sd \
				--with-autoipd-group=avahi \
				--with-autoipd-user=avahi \
				--with-avahi-priv-access-group=network \
				--with-distro=none \
				--with-systemdsystemunitdir=/usr/lib/systemd/system \
				with_dbus_sys=/usr/share/dbus-1/system.d
		]],
			{
				SRC = src,
				GTK3 = first_build and "--disable-gtk3" or "--enable-gtk3",
			}
		)
		sh.run([[cd "$SRC" && sed -i -e 's/ -shared / -Wl,-O1,--as-needed\0/g' libtool]], { SRC = src })
		sh.run([[make -C "$SRC" -j"$(nproc)"]], { SRC = src })
		-- Graphviz's plugins are registered by a hook on installed systems;
		-- hooks do not run in the build's (graphviz 16.1.3-1 needs it).
		sh.run([[test -s /usr/lib/graphviz/config8 || dot -c]])
		-- The API reference (not part of make all).
		sh.run([[make -C "$SRC" doxygen-run]], { SRC = src })
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	sh.run(
		[[
		make -C "$SRC" DESTDIR="$ROOT" install
		find "$ROOT" -name '*.la' -delete
		# Byte-compiled copies of the GTK module are left to the
		# installed Python.
		rm -f "$ROOT"/usr/lib/python*/site-packages/avahi/__pycache__/ServiceTypeDatabase.*
		# As Arch Linux: the locked avahi system user.
		install -d "$ROOT/usr/lib/sysusers.d"
		echo 'u! avahi - "Avahi mDNS/DNS-SD daemon"' > "$ROOT/usr/lib/sysusers.d/avahi.conf"
		install -d "$ROOT/usr/share/doc/avahi"
		cp -r "$SRC/doxygen/html" "$ROOT/usr/share/doc/avahi/html"
	]],
		{ SRC = src }
	)
	if sub == "gtk" then
		files.keep(gtk_files)
	elseif sub == "bookmarks" then
		files.keep(bookmarks_files)
	elseif sub == "docs" then
		files.keep(docs_files)
	else
		files.remove(gtk_files)
		files.remove(bookmarks_files)
		files.remove(docs_files)
	end
	if sub == "main" then
		files.remove(dev_files)
		files.remove(python_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "python" then
		files.keep(python_files)
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests, then the staged programs.
		main = [[
			make -C "$SRC" check
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			"$ROOT/usr/bin/avahi-daemon" --version | grep -F "$TAG"
			"$ROOT/usr/bin/avahi-browse" --help | grep -q 'ignore-local'
			test -x "$ROOT/usr/bin/avahi-autoipd"
			test -e "$ROOT/usr/lib/libavahi-client.so.3"
			test -e "$ROOT/usr/lib/libdns_sd.so.1"
			test -f "$ROOT/usr/lib/systemd/system/avahi-daemon.service"
			test -f "$ROOT/usr/share/dbus-1/system.d/avahi-dbus.conf"
			grep -q 'network' "$ROOT/usr/share/dbus-1/system.d/avahi-dbus.conf"
			grep -qx 'u! avahi - "Avahi mDNS/DNS-SD daemon"' "$ROOT/usr/lib/sysusers.d/avahi.conf"
			test -d "$ROOT/etc/avahi/services"
			test -s "$ROOT/usr/lib/girepository-1.0/Avahi-0.6.typelib"
			ls "$ROOT"/usr/share/man/man8/avahi-daemon.8* >/dev/null
		]],
		dev = [[
			test -L "$ROOT/usr/include/dns_sd.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" \
				avahi-client avahi-glib avahi-gobject avahi-compat-libdns_sd
		]],
		python = [[
			site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
			PYTHONPATH="$site" python3 -c 'import avahi; assert avahi.DBUS_NAME == "org.freedesktop.Avahi"'
			test ! -e "$site/avahi/ServiceTypeDatabase.py"
		]],
		-- The GTK programs need a display: they link the staged UI library
		-- and GTK 3, and the Python ones parse. The first build has only
		-- the Python ones.
		gtk = [[
			if [ "$FIRST_BUILD" = 0 ]; then
				readelf -d "$ROOT/usr/lib/libavahi-ui-gtk3.so.0" | grep -qF '[libgtk-3.so.0]'
				readelf -d "$ROOT/usr/bin/bssh" | grep -qF '[libavahi-ui-gtk3.so.0]'
				readelf -d "$ROOT/usr/bin/avahi-discover-standalone" | grep -qF '[libgtk-3.so.0]'
				test "$(readlink "$ROOT/usr/bin/bvnc")" = bssh
				test -f "$ROOT/usr/share/avahi/interfaces/avahi-discover.ui"
			else
				test ! -e "$ROOT/usr/bin/bssh"
			fi
			python3 -c 'import ast, sys; all(ast.parse(open(f).read()) for f in sys.argv[1:])' \
				"$ROOT/usr/bin/avahi-discover" "$ROOT"/usr/lib/python*/site-packages/avahi/ServiceTypeDatabase.py
			if [ "$FIRST_BUILD" = 0 ]; then
				test -f "$ROOT/usr/include/avahi-ui/avahi-ui.h"
				test -f "$ROOT/usr/lib/pkgconfig/avahi-ui-gtk3.pc"
			fi
		]],
		-- The script parses, and the Twisted modules its built-in web
		-- server uses import.
		bookmarks = [[
			python3 -c 'import ast, sys; ast.parse(open(sys.argv[1]).read())' "$ROOT/usr/bin/avahi-bookmarks"
			grep -q 'from twisted.internet import gireactor' "$ROOT/usr/bin/avahi-bookmarks"
			python3 -c 'from twisted.internet import gireactor; from twisted.web import resource, server'
			ls "$ROOT"/usr/share/man/man1/avahi-bookmarks.1* >/dev/null
		]],
		docs = [[
			test -f "$ROOT/usr/share/doc/avahi/html/index.html"
			ls "$ROOT"/usr/share/doc/avahi/html/*.png >/dev/null
		]],
	}
	sh.run(checks[sub], {
		SRC = src,
		TAG = tag,
		FIRST_BUILD = first_build and "1" or "0",
	})
	return true
end
