local version = ZOI.VERSION or "3.26.10"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (SourceForge), as Arch Linux downloads it; the
-- hash matches Arch Linux's PKGBUILD and Alpine Linux's APKBUILD (sha512).
-- Upstream's signature is not checked (Arch Linux does not either).
local sha512 =
	"037779209c5dced850cbdc6ba592322034d947adadbb8f63ee274bc0e4ddc311bea2c0a07f8bc9abc99d4ee0a742f17def9e7d3ad34a75b989dfc2f17c43c6aa"

-- HP's printer and scanner drivers (hpcups, the hp CUPS backend, the hpaio
-- SANE backend, the fax backend and the hp-* command-line tools), built as
-- Arch Linux builds them, with Arch's patches (patches/: no upgrade
-- command, the models removed in 3.19.1, non-JPEG scanning on the DeskJet
-- 3520, CUPS 2.2 headers, Unicode file names, ipp-usb quirks, reproducible
-- gzip, no URLopener, two scanning crash fixes), the hpcups driver and the
-- .drv files for CUPS, and the hpaio backend enabled in /etc/sane.d/dll.d.
-- Free software only:
-- - HP's proprietary plug-in (hp-plugin downloads it at the user's request)
--   is never shipped.
-- - The tarball's prebuilt libImageProcessor blobs are deleted before the
--   build and not used: --disable-imageProcessor-build leaves out the code
--   that calls it, and a patch the -lImageProcessor that Makefile.am links
--   all the same (Arch Linux applies it on arm64 only).
-- The Qt 5 user interface is built as Arch Linux builds it (--enable-qt5,
-- with @main/python/pyqt5). Differences from Arch Linux:
-- - The GUI is a sub-package, as Fedora's hplip-gui, so hplip itself does
--   not pull in Qt (Arch ships it in hplip with PyQt5 optional):
--     main: the drivers, backends and command-line tools
--     gui:  hp-toolbox, hp-systray and the other GUI-only tools (Fedora's
--           list, but for hp-check, which also runs in a terminal), the
--           ui5 modules, images, desktop entries, AppStream data and icons
-- As Arch Linux, it depends on @main/foomatic-db-engine (hp-setup's hpijs
-- PPD lookup runs foomatic-ppdfile).

metadata({
	name = "hplip",
	repo = "main",
	version = version,
	revision = "4",
	debug = { sub_package = true },
	description = "Drivers for HP DeskJet, OfficeJet, Photosmart, Business Inkjet and some LaserJet",
	long_description = [[
HPLIP runs many printers and multifunction devices of HP, and their scanners.

HP Device Manager shows these devices and what they are doing:

- Ink and toner levels, where the printer reports them
- Cleaning and aligning the print heads
- Settings of the printer and its jobs
- Setting up a new device

Some models need a plug-in from HP that is not free software. It is not in this package; `hp-plugin` downloads it when asked to.
]],
	website = "https://developers.hp.com/hp-linux-imaging-and-printing",
	git = "https://sourceforge.net/projects/hplip/",
	license = "GPL-2.0-or-later AND MIT AND BSD-3-Clause-HP AND IJG AND GPL-2.0-only AND LGPL-2.1-or-later AND BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "HP Inc.",
		website = "https://developers.hp.com/hp-linux-imaging-and-printing",
	},
	sub_packages = { "main", "gui" },
	main_subs = { "main" },
	sub_bins = {
		main = { "hp-setup", "hp-check", "hp-info", "hp-probe", "hp-scan", "hp-clean", "hp-levels" },
		gui = { "hp-toolbox", "hp-systray" },
	},
	sub_provides = {
		main = {},
		gui = {},
	},
	sub_backup = {
		main = { "${usrroot}/etc/hp/hplip.conf", "${usrroot}/etc/sane.d/dll.d/hpaio" },
		gui = {},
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
			commands = { "hp-setup" },
			hints = { dnf = "hplip", pacman = "hplip", apt = "hplip" },
		},
		gui = {
			commands = { "hp-toolbox" },
			hints = { dnf = "hplip-gui", pacman = "hplip", apt = "hplip-gui" },
		},
	},
	tags = { "c++", "python", "printing", "scanning", "driver" },
	sources = {
		{
			-- SourceForge often sends CI another file.
			url = {
				"https://downloads.sourceforge.net/hplip/hplip-" .. version .. ".tar.gz",
				"https://master.dl.sourceforge.net/project/hplip/hplip/" .. version .. "/hplip-" .. version .. ".tar.gz?viasf=1",
			},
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
					"zoi:@core/gcc",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libtool",
					"zoi:@core/libusb",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/python/setuptools",
					"zoi:@core/zlib",
					"zoi:@main/avahi:dev",
					"zoi:@main/cups",
					"zoi:@main/cups:dev",
					"zoi:@main/net-snmp:dev",
					"zoi:@main/sane:dev",
					-- the Qt 5 user interface
					"zoi:@main/python/pyqt5",
					"zoi:@main/python/pyqt5-sip",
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
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/python",
					"zoi:@core/zlib",
					"zoi:@main/avahi",
					"zoi:@main/cups:libs",
					"zoi:@main/foomatic-db-engine",
					"zoi:@main/ghostscript",
					"zoi:@main/net-snmp:libs",
					"zoi:@main/python/dbus-python",
					"zoi:@main/python/distro",
					-- the D-Bus main loop of hp-setup and the fax tools
					"zoi:@main/python/pygobject",
					"zoi:@main/xdg-utils",
				},
				optional = {
					"zoi:@main/cups:for printing",
					"zoi:@extra/hplip-plugin:HP's proprietary plug-in, for the devices that need it (same version)",
					"zoi:@main/sane:for scanning",
					"zoi:@core/libusb:for advanced USB support",
					"zoi:@core/rpcbind:for network support",
					"zoi:@core/wget:for network support",
					"zoi:@main/hplip:gui:for hp-toolbox and the other GUI tools",
				},
			},
			gui = {
				required = {
					"zoi:@core/hicolor-icon-theme",
					"zoi:@core/python",
					"zoi:@main/hplip",
					"zoi:@main/python/pyqt5",
					"zoi:@main/python/pyqt5-sip",
				},
				optional = {
					"zoi:@main/sane:for scanning from hp-toolbox",
				},
			},
		},
	},
})

local src = "hplip-" .. version
-- The GUI sub-package's files (Fedora's hplip-gui, but for hp-check). The
-- first three must exist; the others are moved when installed.
local gui_required = {
	"usr/share/hplip/ui5",
	"usr/share/hplip/toolbox.py",
	"usr/share/hplip/systray.py",
}
local gui_optional = {
	"usr/bin/hp-devicesettings",
	"usr/bin/hp-diagnose_plugin",
	"usr/bin/hp-faxsetup",
	"usr/bin/hp-linefeedcal",
	"usr/bin/hp-makecopies",
	"usr/bin/hp-print",
	"usr/bin/hp-printsettings",
	"usr/bin/hp-systray",
	"usr/bin/hp-toolbox",
	"usr/bin/hp-uiscan",
	"usr/bin/hp-wificonfig",
	"usr/share/applications",
	"usr/share/metainfo",
	"usr/share/icons",
	"usr/share/hplip/devicesettings.py",
	"usr/share/hplip/diagnose_plugin.py",
	"usr/share/hplip/faxsetup.py",
	"usr/share/hplip/linefeedcal.py",
	"usr/share/hplip/makecopies.py",
	"usr/share/hplip/print.py",
	"usr/share/hplip/printsettings.py",
	"usr/share/hplip/uiscan.py",
	"usr/share/hplip/wificonfig.py",
	"usr/share/hplip/data/images",
}

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			# Free software only: HP's prebuilt image processing library is
			# not used, and removed so nothing can link it.
			rm -f prnt/hpcups/libImageProcessor-*.so
			p="$PKGLUADIR/patches"
			patch -Np0 -i "$p/disable_upgrade.patch"
			patch -Np1 -i "$p/0022-Add-include-cups-ppd.h-in-various-places-as-CUPS-2.2.patch"
			patch -Np1 -i "$p/0023-Fix-handling-of-unicode-filenames-in-sixext.py.patch"
			patch -Np1 -i "$p/0003-models.dat-Re-add-drivers-missing-from-3.19.1.patch"
			patch -Np1 -i "$p/0001-Remove-ImageProcessor.patch"
			patch -Np1 -i "$p/0018-Allow-non-JPEG-scanning-on-the-HP-DeskJet-3520-All-i.patch"
			patch -Np1 -i "$p/0024-fix-hp-scanui-desktop-file.patch"
			patch -Np1 -i "$p/reproducible-gzip.patch"
			patch -Np1 -i "$p/hplip-no-urlopener.patch"
			patch -Np1 -i "$p/fix-hp-scan-size-crash.patch"
			patch -Np1 -i "$p/hplip-ipp-usb-quirks-install.patch"
			patch -Np1 -i "$p/hplip-scan-exceed-buf.patch"
			AUTOMAKE='automake --foreign' autoreconf --force --install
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
			# As Arch Linux: the old code does not build with GCC 15's defaults.
			export CFLAGS="${CFLAGS:-} -Wno-deprecated-declarations -Wno-implicit-function-declaration -Wno-return-mismatch"
			./configure --prefix=/usr \
				--enable-qt5 \
				--disable-qt4 \
				--enable-hpcups-install \
				--enable-cups-drv-install \
				--disable-imageProcessor-build \
				--enable-pp-build
			sed -i -e 's/ -shared / -Wl,-O1,--as-needed\0/g' libtool
			# One job, as Arch Linux (the makefiles race).
			make
		]],
			{ SRC = src }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	sh.run(
		[[
		cd "$SRC"
		make -j1 rulesdir=/usr/lib/udev/rules.d DESTDIR="$ROOT" install
		find "$ROOT" -name '*.la' -delete
		# As Arch Linux: hpaio through dll.d instead of upstream's dll.conf
		# edit, no HAL data and no SysV script.
		rm -rf "$ROOT/etc/sane.d" "$ROOT/etc/xdg" "$ROOT/usr/share/hal" "$ROOT/etc/init.d"
		install -dm755 "$ROOT/etc/sane.d/dll.d"
		echo hpaio > "$ROOT/etc/sane.d/dll.d/hpaio"
		# Nothing of HP's binary image processor may remain.
		! find "$ROOT" -name 'libImageProcessor*' | grep -q .
		python -m compileall -q -d /usr/share "$ROOT/usr/share"
		python -O -m compileall -q -d /usr/share "$ROOT/usr/share"
	]],
		{ SRC = src }
	)
	-- The installed GUI files, with their bytecode (__pycache__ entries of
	-- the moved modules go with them).
	sh.run(
		[[
		cd "$ROOT"
		ls -d $OPTIONAL 2>/dev/null > "$BUILD_DIR/hplip-gui.list" || true
		for f in $REQUIRED; do
			test -e "$f" || { echo "missing: $f" >&2; exit 1; }
			echo "$f" >> "$BUILD_DIR/hplip-gui.list"
		done
		for py in $(grep '^usr/share/hplip/[^/]*\.py$' "$BUILD_DIR/hplip-gui.list"); do
			name="$(basename "$py" .py)"
			ls -d usr/share/hplip/__pycache__/"$name".*.pyc 2>/dev/null >> "$BUILD_DIR/hplip-gui.list" || true
		done
	]],
		{
			REQUIRED = table.concat(gui_required, " "),
			OPTIONAL = table.concat(gui_optional, " "),
			BUILD_DIR = BUILD_DIR,
		}
	)
	if sub == "main" then
		sh.run([[cd "$ROOT" && xargs -r rm -rf -- < "$BUILD_DIR/hplip-gui.list"]], { BUILD_DIR = BUILD_DIR })
	elseif sub == "gui" then
		sh.run(
			[[
			keep="$(mktemp -d)"
			cd "$ROOT"
			while read -r f; do
				mkdir -p "$keep/$(dirname "$f")"
				mv "$f" "$keep/$f"
			done < "$BUILD_DIR/hplip-gui.list"
			find "$ROOT" -mindepth 1 -maxdepth 1 -exec rm -r {} +
			cp -a "$keep"/. "$ROOT"/ && rm -r "$keep"
		]],
			{ BUILD_DIR = BUILD_DIR }
		)
	end
	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "gui" then
		-- The GUI tools, their Qt 5 modules and desktop entries.
		sh.run([[
			test -L "$ROOT/usr/bin/hp-toolbox" || test -x "$ROOT/usr/bin/hp-toolbox"
			test -f "$ROOT/usr/share/hplip/toolbox.py"
			test -f "$ROOT/usr/share/hplip/ui5/devmgr5.py"
			ls "$ROOT"/usr/share/applications/*.desktop >/dev/null
			grep -q 'PyQt5' "$ROOT/usr/share/hplip/ui5/devmgr5.py"
		]])
		return true
	end
	sh.run([[
		test -x "$ROOT/usr/lib/cups/filter/hpcups"
		test -x "$ROOT/usr/lib/cups/backend/hp"
		ls "$ROOT"/usr/lib/sane/libsane-hpaio.so.1 >/dev/null
		readelf -d "$ROOT/usr/lib/sane/libsane-hpaio.so.1" | grep -q 'libhpip'
		grep -qx 'hpaio' "$ROOT/etc/sane.d/dll.d/hpaio"
		ls "$ROOT"/usr/share/cups/drv/hp/hpcups.drv >/dev/null
		test -f "$ROOT/usr/share/hplip/data/models/models.dat"
		test -f "$ROOT/etc/hp/hplip.conf"
		test ! -e "$ROOT/usr/share/hplip/ui5"
		test ! -e "$ROOT/usr/bin/hp-toolbox"
		# hp-setup's hpijs lookup goes through @main/foomatic-db-engine.
		grep -rqi 'foomatic' "$ROOT/usr/share/hplip"
	]])
	return true
end
