local version = ZOI.VERSION or "1.34.0"
local sha512 =
	"cfa024a7ddeea3194405749fa2f52a9833eec3234a3c1784f91e59d6857bd92adae286df2b154b4083cf8ac10d7e81b302424aa6486bfc70bc776da36bbd642c"
-- Upstream publishes no release tarball (Arch Linux builds the signed git
-- tag, which needs a checkout); the GitLab archive of the release tag is
-- pinned by hash, which matches Gentoo's Manifest (sha512).

metadata({
	name = "libmbim",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "MBIM modem protocol helper library",
	website = "https://www.freedesktop.org/wiki/Software/libmbim/",
	git = "https://gitlab.freedesktop.org/mobile-broadband/libmbim",
	-- The library is LGPL, the mbimcli and mbim-network tools GPL.
	license = "LGPL-2.1-or-later AND GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Aleksander Morgado and the libmbim contributors",
		website = "https://gitlab.freedesktop.org/mobile-broadband/libmbim",
	},
	bins = {
		"mbim-network",
		"mbimcli",
	},
	provides = { "libmbim-glib.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		libs = { "libmbim-glib.so.4" },
		hints = { dnf = "libmbim", pacman = "libmbim" },
		private = true,
	},
	tags = { "c", "library", "glib", "modem", "mobile-broadband" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bash-completion",
					"zoi:@core/bzip2",
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/help2man",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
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
		base="https://gitlab.freedesktop.org/mobile-broadband/libmbim/-/archive/$VER"
		curl -sSfL --retry 3 --retry-all-errors "$base/libmbim-$VER.tar.bz2" -o "libmbim-$VER.tar.bz2"
		echo "$SHA512  libmbim-$VER.tar.bz2" | sha512sum -c -
		tar -xf "libmbim-$VER.tar.bz2"
	]],
		opts
	)
end

function build()
	-- Options as Arch Linux, except: no GObject introspection data (Zoidberg
	-- has no gobject-introspection) and no API reference (Arch's separate
	-- libmbim-docs; Zoidberg has no gtk-doc). The manual pages are built
	-- with help2man.
	cmd(
		[[
		meson setup "libmbim-$VER" build \
			--prefix=/usr \
			--libexecdir=lib \
			--sbindir=bin \
			--buildtype=plain \
			--wrap-mode=nodownload \
			-Db_pie=true \
			-Dintrospection=false \
			-Dgtk_doc=false \
			-Dman=true \
			-Dbash_completion=true
		meson compile -C build
		meson test -C build --print-errorlogs
	]],
		opts
	)
end

function package()
	cmd([[meson install -C build --no-rebuild --destdir "$ROOT"]], opts)
	zlicense("libmbim-" .. version .. "/LICENSES/GPL-2.0-or-later.txt")
	zlicense("libmbim-" .. version .. "/LICENSES/LGPL-2.1-or-later.txt")
	zdoc("libmbim-" .. version .. "/NEWS")
	zdoc("libmbim-" .. version .. "/README.md")
end

function test()
	cmd(
		[[
		test -e "$ROOT/usr/lib/libmbim-glib.so"
		test -f "$ROOT/usr/lib/pkgconfig/mbim-glib.pc"
		test -x "$ROOT/usr/lib/mbim-proxy"
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/mbimcli" --version
	]],
		opts
	)
	return true
end
