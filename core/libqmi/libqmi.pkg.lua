local version = ZOI.VERSION or "1.38.0"
local sha512 =
	"e0f163b8ef45d80b9de3a74db1c8502761772a9510c9def3169b6f10ef04ce1c7dced2b4e9b6509cd68742dc6e26210b2e74000d99a8e7cb1ab3a7e843c415ca"
-- Upstream publishes no release tarball (Arch Linux builds the signed git
-- tag, which needs a checkout); the GitLab archive of the release tag is
-- pinned by hash. Gentoo and Alpine Linux publish no sha512 for this
-- version's archive, so the hash was computed from the downloaded file.

metadata({
	name = "libqmi",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "QMI modem protocol helper library",
	website = "https://www.freedesktop.org/wiki/Software/libqmi/",
	git = "https://gitlab.freedesktop.org/mobile-broadband/libqmi",
	-- The library is LGPL, the qmicli, qmi-network and qmi-firmware-update
	-- tools GPL.
	license = "LGPL-2.1-or-later AND GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Aleksander Morgado and the libqmi contributors",
		website = "https://gitlab.freedesktop.org/mobile-broadband/libqmi",
	},
	bins = {
		"qmi-firmware-update",
		"qmi-network",
		"qmicli",
	},
	provides = { "libqmi-glib.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		libs = { "libqmi-glib.so.5" },
		hints = { dnf = "libqmi", pacman = "libqmi" },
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
					"zoi:@core/libgudev",
					"zoi:@core/libmbim",
					"zoi:@core/libqrtr-glib",
					"zoi:@core/linux-api-headers",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/systemd:libs",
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
			"zoi:@core/libgudev",
			"zoi:@core/libmbim",
			"zoi:@core/libqrtr-glib",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	cmd(
		[[
		base="https://gitlab.freedesktop.org/mobile-broadband/libqmi/-/archive/$VER"
		curl -sSfL --retry 3 --retry-all-errors "$base/libqmi-$VER.tar.bz2" -o "libqmi-$VER.tar.bz2"
		echo "$SHA512  libqmi-$VER.tar.bz2" | sha512sum -c -
		tar -xf "libqmi-$VER.tar.bz2"
	]],
		opts
	)
end

function build()
	-- Options as Arch Linux (QMI over MBIM, QRTR, RMNET links and udev
	-- support all built), except: no GObject introspection data (Zoidberg
	-- has no gobject-introspection) and no API reference (Arch's separate
	-- libqmi-docs; Zoidberg has no gi-docgen). The manual pages are built
	-- with help2man.
	cmd(
		[[
		meson setup "libqmi-$VER" build \
			--prefix=/usr \
			--libexecdir=lib \
			--sbindir=bin \
			--buildtype=plain \
			--wrap-mode=nodownload \
			-Db_pie=true \
			-Dmbim_qmux=true \
			-Dqrtr=true \
			-Drmnet=true \
			-Dudev=true \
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
	zlicense("libqmi-" .. version .. "/COPYING")
	zlicense("libqmi-" .. version .. "/COPYING.LIB")
	zdoc("libqmi-" .. version .. "/NEWS")
	zdoc("libqmi-" .. version .. "/README.md")
end

function test()
	cmd(
		[[
		test -e "$ROOT/usr/lib/libqmi-glib.so"
		test -f "$ROOT/usr/lib/pkgconfig/qmi-glib.pc"
		test -x "$ROOT/usr/lib/qmi-proxy"
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/qmicli" --version
	]],
		opts
	)
	return true
end
