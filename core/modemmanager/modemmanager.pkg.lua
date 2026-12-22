local version = ZOI.VERSION or "1.24.2"
local once = REQUIRE("once")
local sha512 =
	"692d0699037845f7e189cc854f6fbaab90615c9eaaada83a00a02745d13bd87afac16349a4211425929a84cf373fda18475479bff64c9fe89cb35b361fb45663"
-- Upstream publishes no release tarball (Arch Linux builds the signed git
-- tag, which needs a checkout); the GitLab archive of the release tag is
-- pinned by hash, which matches Gentoo's Manifest (sha512).

-- As Arch Linux's modemmanager pkgbase: `main` is the daemon, its plugins
-- and mmcli (Arch's modemmanager), `libs` the libmm-glib client library
-- with the headers, pkg-config files, GIR and typelib data and Vala API
-- (Arch's libmm-glib), and `docs` the gtk-doc API reference (Arch's
-- modemmanager-docs).
metadata({
	name = "modemmanager",
	repo = "core",
	version = version,
	revision = "3",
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
		docs = {},
	},
	-- Binaries of sub-packages other than the ones above.
	sub_bins = {
		libs = {},
		docs = {},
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
	sub_packages = { "main", "libs", "docs" },
	main_subs = { "main" },
	tags = { "c", "daemon", "modem", "mobile-broadband", "networking" },
	sources = {
		{
			url = "https://gitlab.freedesktop.org/mobile-broadband/ModemManager/-/archive/" .. version .. "/ModemManager-" .. version .. ".tar.bz2",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bash-completion",
					"zoi:@core/bzip2",
					"zoi:@core/dbus",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					-- The GIR and typelib data.
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					-- The API reference.
					"zoi:@core/gtk-doc",
					"zoi:@core/libgudev",
					"zoi:@core/libmbim",
					"zoi:@core/libqmi",
					"zoi:@core/libqrtr-glib",
					"zoi:@core/libxslt",
					"zoi:@core/linux-api-headers",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					-- Authorization (-Dpolkit=permissive).
					"zoi:@core/polkit",
					"zoi:@core/python",
					"zoi:@core/systemd",
					"zoi:@core/systemd:libs",
					"zoi:@core/tar",
					-- The Vala bindings (vapigen).
					"zoi:@core/vala",
					-- test-stub's mock services on a private bus (Arch
					-- Linux's checkdepends).
					"zoi:@main/python/dbus-python",
					"zoi:@main/python/pygobject",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
		sub_packages = {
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
					-- libpolkit-gobject-1 (permissive: root and users polkit
					-- allows may control modems, as Arch Linux).
					"zoi:@core/polkit",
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
			docs = {},
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

-- The files Arch Linux moves from modemmanager to libmm-glib.
local libs_files = [[
	usr/include
	usr/lib/girepository-1.0
	usr/lib/libmm-glib.so*
	usr/lib/pkgconfig
	usr/share/gir-1.0
	usr/share/vala
]]

-- The files Arch Linux moves to modemmanager-docs.
local docs_files = [[
	usr/share/gtk-doc
]]

function prepare()
	once.run("prepared", function()
		cmd(
			[[
			cd "ModemManager-$VER"
			# Arch Linux's cherry-picked fix for the gtk-doc build (upstream
			# commit 1ec2b862 on the 1.24 branch).
			patch -Np1 -i "$PKGLUADIR/patches/0001-docs-Fix-gtk-doc-build.patch"
		]],
			opts
		)
	end)
end

function build()
	-- Options as Arch Linux: polkit (permissive), GObject introspection
	-- data, the Vala bindings and the gtk-doc API reference. The unit tests
	-- are built for test() (Arch Linux does not run them); none is
	-- installed. Arch Linux's cherry-picked fix for Fibocom modems is not
	-- carried (the gtk-doc one is, in prepare()).
	-- Built once, for every sub-package's run (a second meson setup of the
	-- same directory fails).
	once.run("built", function()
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
				-Dpolkit=permissive \
				-Dintrospection=true \
				-Dvapi=true \
				-Dgtk_doc=true \
				-Dman=true \
				-Dbash_completion=true \
				-Dexamples=false \
				-Dtests=true
			meson compile -C build
		]],
			opts
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"
	local sub_opts = {
		check = true,
		env = { VER = version, LIBS_FILES = libs_files, DOCS_FILES = docs_files },
	}

	-- Install into a scratch root and keep the files of this sub-package,
	-- so each sub-package can be built on its own.
	if sub == "main" or sub == "" then
		cmd(
			[[
			TMP_DIR="$(mktemp -d)"
			meson install -C build --no-rebuild --destdir "$TMP_DIR"
			cd "$TMP_DIR"
			for f in $LIBS_FILES $DOCS_FILES; do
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
	elseif sub == "docs" then
		cmd(
			[[
			TMP_DIR="$(mktemp -d)"
			meson install -C build --no-rebuild --destdir "$TMP_DIR"
			cd "$TMP_DIR"
			for f in $DOCS_FILES; do
				mkdir -p "$ROOT/$(dirname "$f")"
				cp -a "$f" "$ROOT/$f"
			done
			cd /
			rm -rf "$TMP_DIR"
		]],
			sub_opts
		)
		zlicense("ModemManager-" .. version .. "/COPYING")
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
			test -s "$ROOT/usr/share/gir-1.0/ModemManager-1.0.gir"
			test -s "$ROOT/usr/lib/girepository-1.0/ModemManager-1.0.typelib"
			test -s "$ROOT/usr/share/vala/vapi/libmm-glib.vapi"
		]],
			opts
		)
	elseif sub == "docs" then
		cmd(
			[[
			test -s "$ROOT/usr/share/gtk-doc/html/ModemManager/index.html"
			test -s "$ROOT/usr/share/gtk-doc/html/libmm-glib/index.html"
		]],
			opts
		)
	else
		-- Upstream's unit tests (AT and QCDM parsing, SMS and modem
		-- helpers, the plugins' quirks, and test-stub against mock services
		-- written with dbus-python and PyGObject); then the staged programs, against
		-- the libmm-glib of the build tree (`libs` is staged separately).
		cmd(
			[[
			meson test -C build --print-errorlogs
			test -f "$ROOT/usr/lib/systemd/system/ModemManager.service"
			test -f "$ROOT/usr/share/dbus-1/system.d/org.freedesktop.ModemManager1.conf"
			ls "$ROOT"/usr/lib/udev/rules.d/*-mm-*.rules >/dev/null
			ls "$ROOT"/usr/lib/ModemManager/libmm-plugin-*.so >/dev/null
			export LD_LIBRARY_PATH="$PWD/build/libmm-glib"
			"$ROOT/usr/bin/mmcli" --version
			"$ROOT/usr/bin/ModemManager" --version
			# polkit support: the daemon links libpolkit-gobject-1 and its
			# actions are installed.
			readelf -d "$ROOT/usr/bin/ModemManager" | grep -q 'libpolkit-gobject-1'
			test -s "$ROOT/usr/share/polkit-1/actions/org.freedesktop.ModemManager1.policy"
		]],
			opts
		)
	end
	return true
end
