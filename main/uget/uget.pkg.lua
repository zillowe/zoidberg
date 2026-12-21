local version = ZOI.VERSION or "2.2.3"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The release tarball (SourceForge, upstream's packaging revision 1); the
-- hash matches Fedora's sources file (sha512) and Arch Linux's PKGBUILD
-- (b2). Upstream signs nothing. patches/ holds Arch Linux's patches and
-- AppStream metadata (their b2sums match the PKGBUILD) and Zoidberg's
-- switch to Ayatana's AppIndicator.
local tarball = "uget-" .. version .. "-1.tar.gz"
local sha512 =
	"a2359200486c60a79d53083f25c627d70f969880765e5c38897e7d35e94540c59e45f294dc10b0863ae812c449d232ad230cae90bb5e0ebded9bcabf2b4b7725"

-- uGet, the GTK 3 download manager (categories, clipboard monitoring,
-- HTML import, scheduling), as Arch Linux builds it: libcurl and OpenSSL,
-- GStreamer for its sounds, libnotify notifications and an AppIndicator
-- tray icon, with RSS notifications off (Arch's --disable-rss-notify and
-- patch: the feed is gone). aria2 (@main/aria2) is the optional second
-- backend, driven over JSON-RPC.
-- Patches, as Arch Linux's: the RSS check off, builds with GCC 10 and GCC
-- 16, the download directory as default folder, and the desktop entry no
-- longer forcing X11 (FS#70837; uGet runs natively on Wayland). Arch's
-- AppStream metadata is installed for software centers.
-- Unlike Arch Linux, the tray icon uses libayatana-appindicator (the
-- maintained AppIndicator, desktop-neutral: KDE Plasma's tray shows it
-- natively) instead of Canonical's libappindicator, so configure.ac is
-- regenerated.

metadata({
	name = "uget",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "GTK download manager featuring download classification and HTML import",
	website = "https://ugetdm.com/",
	git = "https://git.code.sf.net/p/urlget/uget2",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "C.H. Huang and the uGet contributors",
		website = "https://ugetdm.com/",
	},
	bins = { "uget-gtk", "uget-gtk-1to2" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "uget", pacman = "uget", apt = "uget" },
	},
	tags = { "network", "download", "gui", "gtk" },
	sources = {
		{
			url = {
				"https://downloads.sourceforge.net/urlget/" .. tarball,
				"https://src.fedoraproject.org/repo/pkgs/uget/"
					.. tarball
					.. "/sha512/"
					.. sha512
					.. "/"
					.. tarball,
			},
			sha512 = sha512,
		},
		{ path = "patches/uget-disable-rss.patch" },
		{ path = "patches/uget-gcc10.patch" },
		{ path = "patches/uget-gcc16.patch" },
		{ path = "patches/uget-download-dir.patch" },
		{ path = "patches/uget-ayatana-appindicator.patch" },
		{ path = "patches/uget-gtk.appdata.xml" },
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2:devel",
					"zoi:@core/intltool",
					"zoi:@core/make",
					"zoi:@core/openssl",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@main/gnome/gtk3:dev",
					"zoi:@main/gstreamer:dev",
					"zoi:@main/libayatana-appindicator:dev",
					"zoi:@main/libnotify:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/curl",
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/hicolor-icon-theme",
			"zoi:@core/openssl",
			"zoi:@main/cairo",
			"zoi:@main/gdk-pixbuf2",
			"zoi:@main/gnome/gtk3",
			"zoi:@main/gstreamer",
			"zoi:@main/libayatana-appindicator",
			"zoi:@main/libnotify",
			"zoi:@main/pango",
		},
		optional = {
			"zoi:@main/aria2:alternative download backend (aria2 plug-in)",
		},
	},
	test = {
		required = {
			"zoi:@main/appstream",
			"zoi:@main/desktop-file-utils",
		},
	},
})

local src = "uget-" .. version
local patches = {
	"uget-disable-rss.patch",
	"uget-gcc10.patch",
	"uget-gcc16.patch",
	"uget-download-dir.patch",
	"uget-ayatana-appindicator.patch",
}

function prepare()
	once.run("prepared", function()
		for _, p in ipairs(patches) do
			sh.run([[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/$P"]], { SRC = src, P = p })
		end
		-- Don't force the X11 backend (Arch Linux, FS#70837).
		sh.run(
			[[
			sed -i 's/env GDK_BACKEND=x11 //' "$SRC/uget-gtk.desktop"
			cd "$SRC" && autoreconf -fiv
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--sysconfdir=/etc",
			"--localstatedir=/var",
			"--disable-rss-notify",
			"--enable-appindicator=yes",
		})
		autotools.make(src)
	end)
end

function package()
	autotools.install(src)
	sh.run([[install -Dm644 "$PKGLUADIR/patches/uget-gtk.appdata.xml" "$ROOT/usr/share/metainfo/uget-gtk.appdata.xml"]])
	zlicense(src .. "/COPYING")
end

function test()
	-- The staged program links the tray, notification and sound libraries
	-- it was configured with; its desktop entry (no forced X11) and
	-- AppStream metadata validate.
	sh.run([[
		u="$ROOT/usr/bin/uget-gtk"
		test -x "$u" && test -x "$ROOT/usr/bin/uget-gtk-1to2"
		for l in libayatana-appindicator3 libnotify libgstreamer-1.0 libcurl libgtk-3; do
			readelf -d "$u" | grep -q "$l\.so"
		done
		d="$ROOT/usr/share/applications/uget-gtk.desktop"
		desktop-file-validate "$d"
		! grep -q 'GDK_BACKEND' "$d"
		appstreamcli validate --no-net "$ROOT/usr/share/metainfo/uget-gtk.appdata.xml"
		ls "$ROOT"/usr/share/locale/*/LC_MESSAGES/*.mo >/dev/null
	]])
	return true
end
