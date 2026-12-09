local version = ZOI.VERSION or "238"
local sha512 =
	"684061b4fc64a6ea3dd1ac34835279330c7eb2728fad6e3a9d34c0d501be3103d0f96c6d6866c8e257a0027e4f78a6314cb8ba81cda5ddf42ee9ea1a576ec5dc"
-- GNOME publishes unsigned release tarballs (Arch Linux builds the git tag
-- instead). The tarball is pinned by hash, which matches Gentoo's Manifest
-- and Alpine Linux's APKBUILD (sha512).

metadata({
	name = "libgudev",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "GObject bindings for libudev",
	website = "https://gitlab.gnome.org/GNOME/libgudev",
	git = "https://gitlab.gnome.org/GNOME/libgudev",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The libgudev contributors",
		website = "https://gitlab.gnome.org/GNOME/libgudev",
	},
	provides = { "libgudev-1.0.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		libs = { "libgudev-1.0.so.0" },
		hints = { dnf = "libgudev", pacman = "libgudev" },
		private = true,
	},
	tags = { "c", "library", "glib", "udev", "hardware" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/systemd:libs",
					"zoi:@core/tar",
					"zoi:@core/xz",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/systemd:libs",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	cmd(
		[[
		fetch() {
			for base in \
				"https://download.gnome.org/sources/libgudev/$VER" \
				"https://ftp.gnome.org/pub/GNOME/sources/libgudev/$VER"; do
				curl -sSfL --retry 3 --retry-all-errors "$base/$1" -o "$1" && return 0
			done
			return 1
		}
		fetch "libgudev-$VER.tar.xz"
		echo "$SHA512  libgudev-$VER.tar.xz" | sha512sum -c -
		tar -xf "libgudev-$VER.tar.xz"
	]],
		opts
	)
end

function build()
	-- Options as Arch Linux, except: no GObject introspection data and no
	-- Vala bindings (Zoidberg has neither gobject-introspection nor vala),
	-- no API reference (no gtk-doc), and no tests (they need umockdev,
	-- which Zoidberg does not have).
	cmd(
		[[
		meson setup "libgudev-$VER" build \
			--prefix=/usr \
			--libexecdir=lib \
			--sbindir=bin \
			--buildtype=plain \
			--wrap-mode=nodownload \
			-Db_pie=true \
			-Dintrospection=disabled \
			-Dvapi=disabled \
			-Dgtk_doc=false \
			-Dtests=disabled
		meson compile -C build
	]],
		opts
	)
end

function package()
	cmd([[meson install -C build --no-rebuild --destdir "$ROOT"]], opts)
	zlicense("libgudev-" .. version .. "/COPYING")
end

function test()
	cmd(
		[[
		test -e "$ROOT/usr/lib/libgudev-1.0.so"
		test -e "$ROOT/usr/lib/libgudev-1.0.so.0"
		test -f "$ROOT/usr/lib/pkgconfig/gudev-1.0.pc"
		test -f "$ROOT/usr/include/gudev-1.0/gudev/gudev.h"
	]],
		opts
	)
	return true
end
