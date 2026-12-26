local version = ZOI.VERSION or "0.43"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Fedora's sources file (sha512).
-- Its signature (spice-gtk-0.43.tar.xz.asc, Arch Linux checks it) is by
-- Marc-André Lureau's key, which is bound only with SHA-1 self-signatures that
-- Zoi's signature policy rejects, so the release is pinned by hash alone.
local sha512 =
	"b9e19a1f38b1ff6fb80d04fb9b7a5c0c97b3de6e7bc7dd8781701bb7a9b07de3d3e97558e2b408521c39a14ad647ceb44a1b493235ec8aec063f3669dd4ebed4"
-- The USB ACL helper changes device node owners for USB redirection; as
-- Arch Linux's spice-gtk.install, it gets CAP_FOWNER once installed.
local acl_helper = "/usr/lib/spice-client-glib-usb-acl-helper"
local acl_caps = "[ ! -e " .. acl_helper .. " ] || setcap CAP_FOWNER=+ep " .. acl_helper
hooks({
	post_install = { acl_caps },
	post_upgrade = { acl_caps },
})
-- Upstream commit 3f85c575 (the display's cairo scale follows the output scale
-- on Wayland), which Arch Linux applies.
local patches = {
	"3f85c575b0fc7acd0c024ae0f331e09aa7ae0813.patch",
}

-- The SPICE client libraries, as Arch Linux builds spice-gtk:
-- libspice-client-glib (the protocol, GStreamer audio and video decoding,
-- Opus, LZ4, SASL, smart cards through libcacard, USB redirection through
-- usbredir with the polkit-guarded ACL helper and libcap-ng, folder sharing
-- over WebDAV with phodav) and libspice-client-gtk (the GTK 3 display widget,
-- EGL with libepoxy, Wayland pointer constraints), the spicy, spicy-stats and
-- spicy-screenshot tools, introspection data, Vala APIs, the man page and the
-- API reference (gi-docgen). The USB ACL helper gets CAP_FOWNER after
-- installation, as Arch Linux's install script sets it. GNOME Connections and
-- Boxes use it.
-- Split into main (the libraries, typelibs, tools and helper), dev (headers,
-- .so links, pkg-config files, GIRs and vapis) and docs.

local sources = {
	{
		url = "https://www.spice-space.org/download/gtk/spice-gtk-" .. version .. ".tar.xz",
		sha512 = sha512,
	},
}
for _, p in ipairs(patches) do
	table.insert(sources, { path = "patches/" .. p })
end

metadata({
	name = "gtk",
	repo = "main/spice",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "GTK+ client library for SPICE",
	website = "https://www.spice-space.org/",
	git = "https://gitlab.freedesktop.org/spice/spice-gtk",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Red Hat and the SPICE contributors",
		website = "https://gitlab.freedesktop.org/spice/spice-gtk",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "spicy", "spicy-screenshot", "spicy-stats" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libspice-client-glib-2.0.so", "libspice-client-gtk-3.0.so" },
		dev = {},
		docs = {},
	},
	replaces = { "@main/gnome/spice-gtk<=0.43" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libspice-client-glib-2.0.so.8", "libspice-client-gtk-3.0.so.5" },
			hints = { dnf = "spice-gtk3", pacman = "spice-gtk", apt = "libspice-client-gtk-3.0-5" },
		},
	},
	tags = { "c", "library", "gtk", "spice", "remote-desktop" },
	sources = sources,
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/acl:dev",
					"zoi:@core/cyrus-sasl",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/gi-docgen",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/json-glib:dev",
					"zoi:@core/libcap-ng",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libusb",
					"zoi:@core/lz4",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/openssl",
					"zoi:@core/opus:dev",
					"zoi:@core/patch",
					"zoi:@core/perl",
					"zoi:@core/pixman:dev",
					"zoi:@core/pkgconf",
					"zoi:@core/polkit",
					"zoi:@core/usbutils",
					"zoi:@core/vala",
					"zoi:@core/wayland",
					"zoi:@core/wayland-protocols",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/zlib",
					"zoi:@main/cairo:dev",
					"zoi:@main/gnome/gtk3:dev",
					"zoi:@main/gstreamer/gst-plugins-base:dev",
					"zoi:@main/gstreamer:dev",
					"zoi:@main/libcacard:dev",
					"zoi:@main/libepoxy",
					"zoi:@main/libsoup3:dev",
					"zoi:@main/phodav:dev",
					"zoi:@main/python/pyparsing",
					"zoi:@main/spice/protocol",
					"zoi:@main/usbredir:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/acl",
					"zoi:@core/cyrus-sasl:libs",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/json-glib",
					"zoi:@core/libcap-ng",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libusb",
					"zoi:@core/lz4",
					"zoi:@core/openssl",
					"zoi:@core/opus",
					"zoi:@core/pixman",
					"zoi:@core/polkit",
					"zoi:@core/wayland",
					"zoi:@core/xorg/libx11",
					"zoi:@core/zlib",
					"zoi:@main/cairo",
					"zoi:@main/gdk-pixbuf2",
					"zoi:@main/gnome/gtk3",
					"zoi:@main/gstreamer/gst-plugins-base",
					"zoi:@main/gstreamer/gst-plugins-base:libs",
					"zoi:@main/gstreamer/gst-plugins-good",
					"zoi:@main/gstreamer",
					"zoi:@main/libcacard",
					"zoi:@main/libepoxy",
					"zoi:@main/libsoup3",
					"zoi:@main/phodav",
					"zoi:@main/usbredir",
				},
			},
			dev = {
				required = {
					-- its .pc files require theirs
					"zoi:@core/json-glib:dev",
					"zoi:@core/opus:dev",
					"zoi:@main/gnome/gtk3:dev",
					"zoi:@main/spice/gtk",
					"zoi:@main/gstreamer/gst-plugins-base:dev",
					"zoi:@main/gstreamer:dev",
					"zoi:@main/libcacard:dev",
					"zoi:@main/libsoup3:dev",
					"zoi:@main/phodav:dev",
					"zoi:@main/spice/protocol",
					"zoi:@main/usbredir:dev",
				},
			},
			docs = {},
		},
	},
})

local src = "spice-gtk-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libspice-client-glib-2.0.so",
	"usr/lib/libspice-client-gtk-3.0.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
	"usr/share/vala",
}
local docs_files = {
	"usr/share/doc",
}

function prepare()
	once.run("prepared", function()
		for _, p in ipairs(patches) do
			sh.run([[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/$P"]], { SRC = src, P = p })
		end
	end)
end

function build()
	once.run("built", function()
		-- pod2man is in Perl's script directory, which only login shells have
		-- on PATH.
		sh.run([[printf "[binaries]\npod2man = '/usr/bin/core_perl/pod2man'\n" > pod2man.ini]])
		meson.setup(src, "build", {
			"--native-file=pod2man.ini",
			"-Dgtk=enabled",
			"-Dwebdav=enabled",
			"-Dusbredir=enabled",
			"-Dpolkit=enabled",
			"-Dsmartcard=enabled",
			"-Dgtk_doc=enabled",
			"-Drecorder=false",
			"-Dvalgrind=false",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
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
		-- Upstream's tests (as Arch Linux's check()), then the staged files.
		main = [[
			meson test -C build --print-errorlogs
			glib="$ROOT/usr/lib/libspice-client-glib-2.0.so.8"
			readelf -d "$glib" | grep -q 'libusbredirhost'
			readelf -d "$glib" | grep -q 'libphodav-3.0'
			readelf -d "$glib" | grep -q 'libcacard'
			readelf -d "$glib" | grep -q 'libopus'
			readelf -d "$ROOT/usr/lib/libspice-client-gtk-3.0.so.5" | grep -q 'libgtk-3'
			test -x "$ROOT/usr/lib/spice-client-glib-usb-acl-helper"
			test -f "$ROOT/usr/share/polkit-1/actions/org.spice-space.lowlevelusbaccess.policy"
			test -s "$ROOT/usr/lib/girepository-1.0/SpiceClientGtk-3.0.typelib"
			test -x "$ROOT/usr/bin/spicy"
			test -f "$ROOT/usr/share/man/man1/spice-client.1"
		]],
		dev = [[
			test -d "$ROOT/usr/include/spice-client-glib-2.0"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion spice-client-gtk-3.0)" = "$VER"
			test -s "$ROOT/usr/share/gir-1.0/SpiceClientGLib-2.0.gir"
		]],
		docs = [[test -d "$ROOT/usr/share/doc/SpiceClientGLib-2.0"]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
