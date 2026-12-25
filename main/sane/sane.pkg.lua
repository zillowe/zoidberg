local version = ZOI.VERSION or "1.4.0"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitLab's archive of the 1.4.0 tag, as Arch Linux downloads it; the hash
-- is the one in Arch Linux's PKGBUILD (sha512sums). Upstream signs nothing.
local sha512 =
	"69adc9e4a7c7252ff677c510c4112096c3c4b00525113795d5d2ecd0efe8716a556c6c403df685d0e360eae72546ad55ff9dd27b3fde5c5b1b9d13dbcd735465"

-- SANE, the scanner access library and its backends (sane-backends), built
-- as Arch Linux builds it: Arch's GCC 16 fix (patches/, the upstream commit
-- Arch downloads), Avahi (network scanners), libcurl, libgphoto2, libjpeg,
-- libtiff, libpng, libusb, libxml2, Poppler GLib (the escl backend's PDF
-- support), net-snmp, v4l (video4linux devices), parallel ports
-- (libieee1284), the udev rules and hwdb generated from the scanner
-- descriptions, and Arch's files (files/): the saned socket and service, the
-- saned system user (sysusers) and a udev rule giving it access to
-- scanners. Split into:
--   main: libsane.so.1, the backends, scanimage, saned, sane-find-scanner,
--         their configuration, udev and systemd files
--   dev:  the headers, .so link, pkg-config file and sane-config
-- The PostScript and PDF manuals need TeX Live and are not made.

metadata({
	name = "sane",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Scanner Access Now Easy: scanner library and backends",
	website = "http://www.sane-project.org/",
	git = "https://gitlab.com/sane-project/backends",
	license = "GPL-2.0-or-later AND LicenseRef-GPL-2.0-or-later-with-linking-exception",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The SANE project",
		website = "http://www.sane-project.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "scanimage", "sane-find-scanner", "saned", "gamma4scanimage", "umax_pp" },
		dev = { "sane-config" },
	},
	sub_provides = {
		main = { "libsane.so" },
		dev = {},
	},
	-- The backends' configuration (Arch Linux backs up every file of
	-- /etc/sane.d); the ones usually edited.
	sub_backup = {
		main = {
			"${usrroot}/etc/sane.d/dll.conf",
			"${usrroot}/etc/sane.d/net.conf",
			"${usrroot}/etc/sane.d/saned.conf",
		},
		dev = {},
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
			libs = { "libsane.so.1" },
			commands = { "scanimage" },
			hints = { dnf = "sane-backends", pacman = "sane", apt = "sane-utils" },
		},
	},
	tags = { "c", "library", "scanning", "hardware", "daemon" },
	sources = {
		{
			url = "https://gitlab.com/sane-project/backends/-/archive/" .. version .. "/backends-" .. version .. ".tar.gz",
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
					"zoi:@core/autoconf-archive",
					"zoi:@core/automake",
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libpng",
					"zoi:@core/libtiff:dev",
					"zoi:@core/libtool",
					"zoi:@core/libusb",
					"zoi:@core/libxml2",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/systemd",
					"zoi:@core/systemd:libs",
					"zoi:@core/v4l-utils:dev",
					"zoi:@main/avahi:dev",
					"zoi:@main/cairo:dev",
					"zoi:@main/libgphoto2:dev",
					"zoi:@main/libieee1284:dev",
					"zoi:@main/net-snmp:dev",
					"zoi:@main/poppler:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/acl",
					"zoi:@core/bash",
					"zoi:@core/curl",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libpng",
					"zoi:@core/libtiff",
					"zoi:@core/libusb",
					"zoi:@core/libxml2",
					"zoi:@core/systemd",
					"zoi:@core/systemd:libs",
					"zoi:@core/v4l-utils",
					"zoi:@main/avahi",
					"zoi:@main/cairo",
					"zoi:@main/libgphoto2",
					"zoi:@main/libieee1284",
					"zoi:@main/net-snmp:libs",
					"zoi:@main/poppler:glib",
				},
				optional = {
					"zoi:@main/sane-airscan:for driverless (eSCL and WSD) scanners",
				},
			},
			dev = {
				required = {
					"zoi:@main/sane",
				},
			},
		},
	},
})

service({
	units = {
		systemd = { "saned.socket" },
	},
})

local src = "backends-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libsane.so",
	"usr/lib/pkgconfig",
	"usr/bin/sane-config",
	"usr/share/man/man1/sane-config.1*",
}

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			# The licence of libsane's linking exception, as Arch Linux writes it.
			sed '1,41p' "$SRC/backend/dll.c" > LicenseRef-GPL-2.0-or-later-with-linking-exception.txt
			cd "$SRC"
			patch -p1 < "$PKGLUADIR/patches/sane-gcc16.patch"
			# As Arch Linux: the English variants of the translations, and the
			# version for the archive, which has no git metadata.
			cp -v po/en_GB.po po/en@quot.po
			cp -v po/en_GB.po po/en@boldquot.po
			printf "%s\n" "$VER" > .tarball-version
			printf "%s\n" "$VER" > .version
			autoreconf -fiv
		]],
			{ SRC = src, VER = version }
		)
	end)
end

function build()
	once.run("built", function()
		sh.run(
			[[
			cd "$SRC"
			./configure \
				--prefix=/usr \
				--disable-locking \
				--disable-rpath \
				--disable-static \
				--docdir=/usr/share/doc/sane \
				--enable-pthread \
				--localstatedir=/var \
				--sbindir=/usr/bin \
				--sysconfdir=/etc \
				--with-avahi \
				--with-libcurl \
				--with-pic \
				--with-poppler-glib \
				--with-systemd \
				--with-usb
			sed -e 's/ -shared / -Wl,-O1,--as-needed\0/g' -i libtool
			make -j"$(nproc)"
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
		make DESTDIR="$ROOT" install
		find "$ROOT" -name '*.la' -delete
		# As Arch Linux: udev rules and hwdb for the scanners SANE knows.
		install -dm755 "$ROOT/usr/lib/udev/rules.d" "$ROOT/usr/lib/udev/hwdb.d"
		tools/sane-desc -m udev+hwdb -s doc/descriptions/ > "$ROOT/usr/lib/udev/rules.d/65-sane.rules"
		tools/sane-desc -m udev+hwdb -s doc/descriptions-external/ >> "$ROOT/usr/lib/udev/rules.d/65-sane.rules"
		tools/sane-desc -m hwdb -s doc/descriptions/ > "$ROOT/usr/lib/udev/hwdb.d/20-sane.hwdb"
		printf "\n" >> "$ROOT/usr/lib/udev/hwdb.d/20-sane.hwdb"
		tools/sane-desc -m hwdb -s doc/descriptions-external/ >> "$ROOT/usr/lib/udev/hwdb.d/20-sane.hwdb"
		install -Dm644 "$PKGLUADIR/files/saned.socket" -t "$ROOT/usr/lib/systemd/system/"
		install -Dm644 "$PKGLUADIR/files/saned.service" "$ROOT/usr/lib/systemd/system/saned@.service"
		install -Dm644 "$PKGLUADIR/files/66-saned.rules" -t "$ROOT/usr/lib/udev/rules.d/"
		install -Dm644 "$PKGLUADIR/files/sane.sysusers" "$ROOT/usr/lib/sysusers.d/sane.conf"
		rm -rf "$ROOT/usr/share/doc/sane/ChangeLogs"
	]],
		{ SRC = src }
	)
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
	zlicense("LicenseRef-GPL-2.0-or-later-with-linking-exception.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests, then the staged programs and files.
		main = [[
			make -C "$SRC" check
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			"$ROOT/usr/bin/scanimage" --version | grep -F "$VER"
			ls "$ROOT"/usr/lib/sane/libsane-escl.so.1 >/dev/null
			readelf -d "$ROOT/usr/lib/sane/libsane-escl.so.1" | grep -q 'libpoppler-glib'
			grep -q 'libsane_matched' "$ROOT/usr/lib/udev/rules.d/65-sane.rules"
			test -s "$ROOT/usr/lib/udev/hwdb.d/20-sane.hwdb"
			test -f "$ROOT/usr/lib/sysusers.d/sane.conf"
			test -f "$ROOT/etc/sane.d/dll.conf"
		]],
		dev = [[
			test -f "$ROOT/usr/include/sane/sane.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" sane-backends
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
