local version = ZOI.VERSION or "1.6.1"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball, which carries the keycodemapdb subproject Arch
-- Linux checks out; the hash matches Gentoo's Manifest (sha512), and its
-- sha256 GNOME's own checksum file. Arch Linux builds the git tag signed by
-- Daniel P. Berrangé, which needs a checkout; the tarball is not signed.
local sha512 =
	"2affbc54a193d2684037a501421996080022dc7477000b5c95f11adfa33d93da32fe1b1172c2848deefb8af45427b18a02401f5459139c3cec0f96d654f814a8"
local series = version:match("^(%d+%.%d+)")

-- The VNC client libraries, as Arch Linux builds its gtk-vnc pkgbase:
-- libgvnc (the protocol, with TLS through GnuTLS, SASL authentication and
-- the GMP-based Diffie-Hellman of Apple's ARD), libgvncpulse (audio through
-- PulseAudio's simple API) and libgtk-vnc (the GTK 3 display widget), the
-- gvnccapture tool with its man page, the gvncviewer example program Arch
-- Linux installs, introspection data, Vala APIs and the API reference
-- (gi-docgen, Arch's gtk-vnc-docs). GNOME Connections and Boxes use it.
-- Split into main (the libraries, typelibs and tools), dev (headers, .so
-- links, pkg-config files, GIRs and vapis) and docs.

local sources = {
	{
		url = {
			"https://download.gnome.org/sources/gtk-vnc/" .. series .. "/gtk-vnc-" .. version .. ".tar.xz",
			"https://ftp.gnome.org/pub/GNOME/sources/gtk-vnc/" .. series .. "/gtk-vnc-" .. version .. ".tar.xz",
		},
		sha512 = sha512,
	},
}

metadata({
	name = "gtk-vnc",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "VNC viewer widget for GTK",
	website = "https://gitlab.gnome.org/GNOME/gtk-vnc",
	git = "https://gitlab.gnome.org/GNOME/gtk-vnc",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Daniel P. Berrangé and the gtk-vnc contributors",
		website = "https://gitlab.gnome.org/GNOME/gtk-vnc",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "gvnccapture", "gvncviewer" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libgtk-vnc-2.0.so", "libgvnc-1.0.so", "libgvncpulse-1.0.so" },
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
			libs = { "libgtk-vnc-2.0.so.0", "libgvnc-1.0.so.0", "libgvncpulse-1.0.so.0" },
			hints = { dnf = "gtk-vnc2", pacman = "gtk-vnc", apt = "libgtk-vnc-2.0-0" },
		},
	},
	tags = { "c", "library", "gtk", "vnc", "remote-desktop" },
	sources = sources,
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cyrus-sasl",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/gi-docgen",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gmp",
					"zoi:@core/gnutls",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
					"zoi:@core/pulseaudio:dev",
					"zoi:@core/python",
					"zoi:@core/vala",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/zlib",
					"zoi:@main/cairo:dev",
					"zoi:@main/gdk-pixbuf2:dev",
					"zoi:@main/gnome/gtk3:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/cyrus-sasl:libs",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/gmp",
					"zoi:@core/gnutls",
					"zoi:@core/pulseaudio:libs",
					"zoi:@core/xorg/libx11",
					"zoi:@core/zlib",
					"zoi:@main/cairo",
					"zoi:@main/gdk-pixbuf2",
					"zoi:@main/gnome/gtk3",
				},
			},
			dev = {
				required = {
					-- its .pc files require theirs
					"zoi:@core/pulseaudio:dev",
					"zoi:@main/gnome/gtk-vnc",
					"zoi:@main/gnome/gtk3:dev",
				},
			},
			docs = {},
		},
	},
})

local src = "gtk-vnc-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libgtk-vnc-2.0.so",
	"usr/lib/libgvnc-1.0.so",
	"usr/lib/libgvncpulse-1.0.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
	"usr/share/vala",
}
local docs_files = {
	"usr/share/doc",
}

function build()
	once.run("built", function()
		-- pod2man is in Perl's script directory, which only login shells have
		-- on PATH.
		sh.run([[printf "[binaries]\npod2man = '/usr/bin/core_perl/pod2man'\n" > pod2man.ini]])
		meson.setup(src, "build", {
			"--native-file=pod2man.ini",
			"-Dintrospection=enabled",
			"-Dpulseaudio=enabled",
			"-Dsasl=enabled",
			"-Dwith-vala=enabled",
			"-Dgi-docs=enabled",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	sh.run([[install -Dt "$ROOT/usr/bin" build/examples/gvncviewer]])
	if sub == "main" then
		files.remove(dev_files)
		files.remove(docs_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "docs" then
		files.keep(docs_files)
	end

	zlicense(src .. "/COPYING.LIB")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (as Arch Linux's check()), then the staged files.
		main = [[
			meson test -C build --print-errorlogs
			readelf -d "$ROOT/usr/lib/libgvnc-1.0.so.0" | grep -q 'libgnutls'
			readelf -d "$ROOT/usr/lib/libgvnc-1.0.so.0" | grep -q 'libsasl2'
			readelf -d "$ROOT/usr/lib/libgvncpulse-1.0.so.0" | grep -q 'libpulse-simple'
			readelf -d "$ROOT/usr/lib/libgtk-vnc-2.0.so.0" | grep -q 'libgtk-3'
			test -s "$ROOT/usr/lib/girepository-1.0/GtkVnc-2.0.typelib"
			test -x "$ROOT/usr/bin/gvnccapture"
			test -x "$ROOT/usr/bin/gvncviewer"
			test -f "$ROOT/usr/share/man/man1/gvnccapture.1"
		]],
		dev = [[
			test -f "$ROOT/usr/include/gtk-vnc-2.0/gtk-vnc.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion gtk-vnc-2.0)" = "$VER"
			test -s "$ROOT/usr/share/gir-1.0/GVnc-1.0.gir"
			test -f "$ROOT/usr/share/vala/vapi/gtk-vnc-2.0.vapi"
		]],
		docs = [[ls -d "$ROOT"/usr/share/doc/gtk-vnc* >/dev/null]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
