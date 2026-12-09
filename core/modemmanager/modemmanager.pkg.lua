local version = ZOI.VERSION or "1.24.2"
local sha512 =
	"692d0699037845f7e189cc854f6fbaab90615c9eaaada83a00a02745d13bd87afac16349a4211425929a84cf373fda18475479bff64c9fe89cb35b361fb45663"
-- Upstream publishes no release tarball (Arch Linux builds the signed git
-- tag, which needs a checkout); the GitLab archive of the release tag is
-- pinned by hash, which matches Gentoo's Manifest (sha512).

-- As Arch Linux's modemmanager pkgbase: `main` is the daemon, its plugins
-- and mmcli (Arch's modemmanager), and `libs` the libmm-glib client library
-- with the headers and pkg-config files (Arch's libmm-glib). Arch's
-- modemmanager-docs (gtk-doc API reference) is not packaged: Zoidberg has no
-- gtk-doc.
metadata({
	name = "modemmanager",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Mobile broadband modem management service",
	website = "https://www.freedesktop.org/wiki/Software/ModemManager/",
	git = "https://gitlab.freedesktop.org/mobile-broadband/ModemManager",
	-- The daemon and mmcli are GPL, libmm-glib (`libs`) LGPL.
	license = "GPL-2.0-or-later AND LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The ModemManager contributors",
		website = "https://gitlab.freedesktop.org/mobile-broadband/ModemManager",
	},
	bins = {
		"ModemManager",
		"mmcli",
	},
	sub_provides = {
		libs = { "libmm-glib.so" },
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for the library.
	sub_compat = {
		libs = {
			libs = { "libmm-glib.so.0" },
			hints = { dnf = "ModemManager-glib", pacman = "libmm-glib" },
			private = true,
		},
	},
	sub_packages = { "main", "libs" },
	main_subs = { "main" },
	tags = { "c", "daemon", "modem", "mobile-broadband", "networking" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bash-completion",
					"zoi:@core/bzip2",
					"zoi:@core/curl",
					"zoi:@core/dbus",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/libgudev",
					"zoi:@core/libmbim",
					"zoi:@core/libqmi",
					"zoi:@core/libqrtr-glib",
					"zoi:@core/libxslt",
					"zoi:@core/linux-api-headers",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/systemd",
					"zoi:@core/systemd:libs",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
		sub_packages = {
			-- Arch Linux's polkit is left out (Zoidberg has none; the daemon
			-- is built without polkit, so only root may control modems).
			main = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libgudev",
					"zoi:@core/libmbim",
					"zoi:@core/libqmi",
					"zoi:@core/libqrtr-glib",
					"zoi:@core/mobile-broadband-provider-info",
					"zoi:@core/modemmanager:libs",
					"zoi:@core/ppp",
					"zoi:@core/systemd:libs",
				},
				optional = {
					"zoi:@core/usb_modeswitch: modems that show up as a storage drive first",
				},
			},
			libs = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
				},
			},
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

-- The files Arch Linux moves from modemmanager to libmm-glib.
local libs_files = [[
	usr/include
	usr/lib/libmm-glib.so*
	usr/lib/pkgconfig
]]

function prepare()
	cmd(
		[[
		base="https://gitlab.freedesktop.org/mobile-broadband/ModemManager/-/archive/$VER"
		curl -sSfL --retry 3 --retry-all-errors "$base/ModemManager-$VER.tar.bz2" -o "ModemManager-$VER.tar.bz2"
		echo "$SHA512  ModemManager-$VER.tar.bz2" | sha512sum -c -
		tar -xf "ModemManager-$VER.tar.bz2"
	]],
		opts
	)
end

function build()
	-- Options as Arch Linux, except: no polkit (Zoidberg has none), no
	-- GObject introspection data and no Vala bindings (Zoidberg has neither
	-- gobject-introspection nor vala), no API reference (no gtk-doc), and
	-- the unit tests are not built (Arch Linux does not run them either).
	-- Arch Linux's two cherry-picked fixes (gtk-doc build, Fibocom modems)
	-- are not carried: the first only affects the documentation.
	cmd(
		[[
		meson setup "ModemManager-$VER" build \
			--prefix=/usr \
			--libexecdir=lib \
			--sbindir=bin \
			--buildtype=plain \
			--wrap-mode=nodownload \
			-Db_pie=true \
			-Ddbus_policy_dir=/usr/share/dbus-1/system.d \
			-Dsystemdsystemunitdir=/usr/lib/systemd/system \
			-Dudevdir=/usr/lib/udev \
			-Dsystemd_journal=true \
			-Dsystemd_suspend_resume=true \
			-Dpolkit=no \
			-Dintrospection=false \
			-Dvapi=false \
			-Dgtk_doc=false \
			-Dman=true \
			-Dbash_completion=true \
			-Dexamples=false \
			-Dtests=false
		meson compile -C build
	]],
		opts
	)
end

function package(args)
	local sub = (args and args.sub) or "main"
	local sub_opts = { check = true, env = { VER = version, LIBS_FILES = libs_files } }

	-- Install into a scratch root and keep the files of this sub-package,
	-- so each sub-package can be built on its own.
	if sub == "main" or sub == "" then
		cmd(
			[[
			TMP_DIR="$(mktemp -d)"
			meson install -C build --no-rebuild --destdir "$TMP_DIR"
			cd "$TMP_DIR"
			for f in $LIBS_FILES; do
				rm -rf $f
			done
			mkdir -p "$ROOT"
			cp -a . "$ROOT/"
			cd /
			rm -rf "$TMP_DIR"
		]],
			sub_opts
		)
		zlicense("ModemManager-" .. version .. "/COPYING")
		zdoc("ModemManager-" .. version .. "/NEWS")
		zdoc("ModemManager-" .. version .. "/README.md")
	elseif sub == "libs" then
		cmd(
			[[
			TMP_DIR="$(mktemp -d)"
			meson install -C build --no-rebuild --destdir "$TMP_DIR"
			cd "$TMP_DIR"
			for f in $LIBS_FILES; do
				for p in $f; do
					mkdir -p "$ROOT/$(dirname "$p")"
					cp -a "$p" "$ROOT/$p"
				done
			done
			cd /
			rm -rf "$TMP_DIR"
		]],
			sub_opts
		)
		zlicense("ModemManager-" .. version .. "/COPYING.LIB")
	end
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "libs" then
		cmd(
			[[
			test -e "$ROOT/usr/lib/libmm-glib.so"
			test -e "$ROOT/usr/lib/libmm-glib.so.0"
			test -f "$ROOT/usr/lib/pkgconfig/mm-glib.pc"
			test -f "$ROOT/usr/include/libmm-glib/libmm-glib.h"
		]],
			opts
		)
	else
		-- The staged programs, against the libmm-glib of the build tree
		-- (`libs` is staged separately).
		cmd(
			[[
			test -f "$ROOT/usr/lib/systemd/system/ModemManager.service"
			test -f "$ROOT/usr/share/dbus-1/system.d/org.freedesktop.ModemManager1.conf"
			ls "$ROOT"/usr/lib/udev/rules.d/*-mm-*.rules >/dev/null
			ls "$ROOT"/usr/lib/ModemManager/libmm-plugin-*.so >/dev/null
			export LD_LIBRARY_PATH="$PWD/build/libmm-glib"
			"$ROOT/usr/bin/mmcli" --version
			"$ROOT/usr/bin/ModemManager" --version
		]],
			opts
		)
	end
	return true
end
