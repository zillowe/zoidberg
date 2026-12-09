local version = ZOI.VERSION or "1.4.0"
local sha512 =
	"675d5c33146677f2e1c7925cfa5559c2108ddb9a18a0aadb67686e2e6640a84f67ea64757c773b87ecc44b9b4e8d14e722145450a72128e5a6c5892f528cea1f"
-- Upstream publishes no release tarball (Arch Linux builds the signed git
-- tag, which needs a checkout); the GitLab archive of the release tag is
-- pinned by hash, which matches Gentoo's Manifest (sha512).

metadata({
	name = "libqrtr-glib",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Qualcomm IPC Router protocol helper library",
	website = "https://gitlab.freedesktop.org/mobile-broadband/libqrtr-glib",
	git = "https://gitlab.freedesktop.org/mobile-broadband/libqrtr-glib",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Aleksander Morgado and the libqrtr-glib contributors",
		website = "https://gitlab.freedesktop.org/mobile-broadband/libqrtr-glib",
	},
	provides = { "libqrtr-glib.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		libs = { "libqrtr-glib.so.0" },
		hints = { dnf = "libqrtr-glib", pacman = "libqrtr-glib" },
		private = true,
	},
	tags = { "c", "library", "glib", "modem", "mobile-broadband" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bzip2",
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glib2",
			"zoi:@core/glibc",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	cmd(
		[[
		base="https://gitlab.freedesktop.org/mobile-broadband/libqrtr-glib/-/archive/$VER"
		curl -sSfL --retry 3 --retry-all-errors "$base/libqrtr-glib-$VER.tar.bz2" -o "libqrtr-glib-$VER.tar.bz2"
		echo "$SHA512  libqrtr-glib-$VER.tar.bz2" | sha512sum -c -
		tar -xf "libqrtr-glib-$VER.tar.bz2"
	]],
		opts
	)
end

function build()
	-- Options as Arch Linux, except: no GObject introspection data (Zoidberg
	-- has no gobject-introspection) and no API reference (no gi-docgen).
	cmd(
		[[
		meson setup "libqrtr-glib-$VER" build \
			--prefix=/usr \
			--libexecdir=lib \
			--sbindir=bin \
			--buildtype=plain \
			--wrap-mode=nodownload \
			-Db_pie=true \
			-Dintrospection=false \
			-Dgtk_doc=false
		meson compile -C build
		meson test -C build --print-errorlogs
	]],
		opts
	)
end

function package()
	cmd([[meson install -C build --no-rebuild --destdir "$ROOT"]], opts)
	zlicense("libqrtr-glib-" .. version .. "/LICENSES/LGPL-2.1-or-later.txt")
end

function test()
	cmd(
		[[
		test -e "$ROOT/usr/lib/libqrtr-glib.so"
		test -e "$ROOT/usr/lib/libqrtr-glib.so.0"
		test -f "$ROOT/usr/lib/pkgconfig/qrtr-glib.pc"
		test -f "$ROOT/usr/include/libqrtr-glib/libqrtr-glib.h"
	]],
		opts
	)
	return true
end
