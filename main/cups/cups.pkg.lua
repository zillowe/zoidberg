local version = ZOI.VERSION or "2.4.21"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (GitHub release), as Arch Linux downloads it;
-- the hash matches Fedora's sources file (sha512), and the tarball is
-- checked against its signature with the key Arch Linux lists.
local sha512 =
	"146968ec9c9c6c281c796a949f6520ec03d16f823c368f0b4c4fb0877a3d8bc8fb1ccd053dcf266a9c0dcd441af355e62a87f3c0f576962628e224a823de026a"
-- Zdenek Dohnal, who signs the releases (listed by Arch Linux).
local signing_keys = { "7082A0A50A2E92640F3880E0E4522DCC9B246FF7" }

-- The OpenPrinting CUPS print system, built and split as Arch Linux's cups
-- and libcups: Arch's three patches (patches/: the state directory, binding
-- to not yet configured addresses, supplementary groups of the filters),
-- PAM authentication (Arch's PAM file), D-Bus notifications, GnuTLS, Avahi
-- (DNS-SD sharing and discovery), libpaper's default paper size, raw
-- printing, libusb's USB backend, the cups helper user and group with
-- Arch's fixed ID 209 (sysusers, files/) and Arch's logrotate file.
--   main: cupsd, the client commands (lp, lpr, lpstat, lpadmin...), the
--         backends, filters, web interface, units, sockets, D-Bus and PAM
--         files
--   libs: libcups.so.2 and libcupsimage.so.2 (Arch's libcups)
--   dev:  the headers, .so links, pkg-config file and cups-config (in Arch's
--         libcups)
-- Differences from Arch Linux:
-- - Without root, `make install` cannot give /etc/cups and its files to the
--   cups group; usr/lib/tmpfiles.d/cups-permissions.conf does that at boot
--   (Arch's package does it with chgrp).
-- - Kerberos is off (--disable-gssapi), as in Arch's clean-chroot build,
--   which has no krb5.
-- cups-filters supplies the filters that turn documents into printer data;
-- cups-browsed adds remote queues; ipp-usb serves IPP-over-USB printers.

-- First build: while true, main goes without its runtime dependency on
-- @main/cups/filters (nothing changes in the build). cups-filters builds
-- against this package, and installing it for that build would need
-- cups-filters first: the first build is published without the runtime
-- dependency, the second pass restores it.
-- The dependencies only the full build has are wrapped in
-- full_build_only(...), last in their lists. Set false after the first
-- publish (history rewrite second pass).
local first_build = false

-- Its arguments, or nothing while first_build is true.
local function full_build_only(...)
	if first_build then
		return
	end
	return ...
end

metadata({
	name = "cups",
	repo = "main",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "OpenPrinting CUPS, the standards-based printing system",
	website = "https://openprinting.github.io/cups/",
	git = "https://github.com/OpenPrinting/cups",
	license = "Apache-2.0 WITH LLVM-exception AND BSD-3-Clause AND Zlib AND BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "OpenPrinting and the CUPS contributors",
		website = "https://openprinting.github.io/",
	},
	sub_packages = { "main", "libs", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {
			"cancel",
			"cupsaccept",
			"cupsctl",
			"cupsd",
			"cupstestppd",
			"ipptool",
			"lp",
			"lpadmin",
			"lpc",
			"lpinfo",
			"lpoptions",
			"lpq",
			"lpr",
			"lprm",
			"lpstat",
		},
		libs = {},
		dev = { "cups-config" },
	},
	sub_provides = {
		main = {},
		libs = { "libcups.so", "libcupsimage.so" },
		dev = {},
	},
	sub_backup = {
		main = {
			"${usrroot}/etc/cups/cupsd.conf",
			"${usrroot}/etc/cups/snmp.conf",
			"${usrroot}/etc/cups/printers.conf",
			"${usrroot}/etc/cups/classes.conf",
			"${usrroot}/etc/cups/cups-files.conf",
			"${usrroot}/etc/cups/subscriptions.conf",
			"${usrroot}/etc/logrotate.d/cups",
			"${usrroot}/etc/pam.d/cups",
		},
		libs = {},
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
			commands = { "lp", "lpstat" },
			hints = { dnf = "cups", pacman = "cups", apt = "cups" },
		},
		libs = {
			libs = { "libcups.so.2" },
			hints = { dnf = "cups-libs", pacman = "libcups", apt = "libcups2t64" },
		},
	},
	tags = { "c", "daemon", "printing", "ipp", "library" },
	sources = {
		{
			url = "https://github.com/OpenPrinting/cups/releases/download/v"
				.. version
				.. "/cups-"
				.. version
				.. "-source.tar.gz",
			sha512 = sha512,
			sig = ".sig",
			keys = signing_keys,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/acl",
					"zoi:@core/autoconf",
					"zoi:@core/dbus",
					"zoi:@core/gcc",
					"zoi:@core/gnutls",
					"zoi:@core/libusb",
					"zoi:@core/make",
					"zoi:@core/pam",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/systemd",
					"zoi:@core/systemd:libs",
					"zoi:@core/zlib",
					"zoi:@main/avahi:dev",
					"zoi:@main/libpaper:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/acl",
					"zoi:@core/dbus",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/gnutls",
					"zoi:@core/hicolor-icon-theme",
					"zoi:@core/libusb",
					"zoi:@core/pam",
					"zoi:@core/systemd",
					"zoi:@core/systemd:libs",
					"zoi:@main/avahi",
					"zoi:@main/cups:libs",
					"zoi:@main/libpaper",
					-- see the first build at the top
					full_build_only("zoi:@main/cups/filters"),
				},
				optional = {
					"zoi:@main/cups/browsed:to browse the network for remote queues and IPP printers",
					"zoi:@main/ipp-usb:for IPP-over-USB printers",
					"zoi:@main/colord:for ICC colour profiles",
					"zoi:@main/xdg-utils:for the desktop file",
					"zoi:@core/logrotate:to rotate the logs",
				},
			},
			libs = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/gnutls",
					"zoi:@core/zlib",
					"zoi:@main/avahi",
				},
			},
			dev = {
				required = {
					"zoi:@main/cups:libs",
					"zoi:@core/gnutls",
					"zoi:@core/zlib",
					-- Its .pc files require these.
					"zoi:@main/avahi:dev",
				},
			},
		},
	},
})

-- All three: a socket or path left on would start cupsd again.
service({
	units = {
		systemd = { "cups.socket", "cups.path", "cups.service" },
	},
})

local src = "cups-" .. version
local split = {
	libs = { "usr/lib/libcups.so.*", "usr/lib/libcupsimage.so.*" },
	dev = {
		"usr/include",
		"usr/lib/libcups.so",
		"usr/lib/libcupsimage.so",
		"usr/lib/pkgconfig",
		"usr/bin/cups-config",
		"usr/share/man/man1/cups-config.1*",
	},
}

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			for p in cups-2.4.0-statedir.patch cups-freebind.patch guid.patch; do
				patch -Np1 -i "$PKGLUADIR/patches/$p"
			done
			aclocal -I config-scripts
			autoconf -I config-scripts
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
			export DSOFLAGS="${LDFLAGS:-}"
			./configure --prefix=/usr \
				--sysconfdir=/etc \
				--localstatedir=/var \
				--sbindir=/usr/bin \
				--libdir=/usr/lib \
				--with-logdir=/var/log/cups \
				--with-docdir=/usr/share/cups/doc \
				--with-exe-file-perm=0755 \
				--with-cups-user=209 \
				--with-cups-group=209 \
				--with-max-log-size=0 \
				--enable-pam=yes \
				--enable-raw-printing \
				--enable-dbus=yes \
				--with-tls=gnutls \
				--with-dbusdir=/usr/share/dbus-1 \
				--enable-relro \
				--enable-libpaper \
				--disable-gssapi \
				--with-optim="${CFLAGS:-}"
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
		make BUILDROOT="$ROOT" install-headers install-libs install-data install-exec
		install -m755 cups-config "$ROOT/usr/bin/cups-config"
		rm -rf "$ROOT"/etc/rc*.d "$ROOT/etc/init.d" "$ROOT/etc/xinetd.d" "$ROOT/run"
		install -Dm644 "$PKGLUADIR/files/cups.logrotate" "$ROOT/etc/logrotate.d/cups"
		install -Dm644 "$PKGLUADIR/files/cups.pam" "$ROOT/etc/pam.d/cups"
		install -Dm644 "$PKGLUADIR/files/cups.sysusers" "$ROOT/usr/lib/sysusers.d/cups.conf"
		chmod 755 "$ROOT/var/spool" "$ROOT/etc"
		# As Arch Linux: cupsd runs its helpers as the cups user and group.
		sed -i 's:#User 209:User 209:; s:#Group 209:Group 209:' \
			"$ROOT/etc/cups/cups-files.conf" "$ROOT/etc/cups/cups-files.conf.default"
		install -dm700 "$ROOT/etc/cups/ssl"
		touch "$ROOT/etc/cups/printers.conf" "$ROOT/etc/cups/classes.conf" "$ROOT/etc/cups/subscriptions.conf"
		# What Arch's chgrp -R 209 /etc/cups does, at boot.
		install -d "$ROOT/usr/lib/tmpfiles.d"
		cat > "$ROOT/usr/lib/tmpfiles.d/cups-permissions.conf" <<-'EOF'
		z /etc/cups 0755 root cups -
		z /etc/cups/classes.conf 0600 root cups -
		z /etc/cups/cups-files.conf 0640 root cups -
		z /etc/cups/cupsd.conf 0640 root cups -
		z /etc/cups/printers.conf 0600 root cups -
		z /etc/cups/snmp.conf 0640 root cups -
		z /etc/cups/subscriptions.conf 0640 root cups -
		Z /etc/cups/ppd 0755 root cups -
		Z /etc/cups/ssl 0700 root cups -
		EOF
		# As Arch Linux: xdg-open for the web interface, gzipped sample PPDs,
		# no client.conf manual page, no banner filter and no page log.
		sed -i 's|^Exec=htmlview http://localhost:631/|Exec=xdg-open http://localhost:631/|g' \
			"$ROOT/usr/share/applications/cups.desktop"
		find "$ROOT/usr/share/cups/model" -name '*.ppd' -exec gzip -n9f {} +
		rm -f "$ROOT/usr/share/man/man5/client.conf.5"
		sed -i -E 's:^(.*\s+bannertops\s*)$:#\1:' "$ROOT/usr/share/cups/mime/mime.convs"
		sed -i -e 's:PageLogFormat:#PageLogFormat:' "$ROOT"/etc/cups/cupsd.conf*
	]],
		{ SRC = src }
	)
	if sub == "main" then
		files.remove(split.libs)
		files.remove(split.dev)
	else
		files.keep(split[sub])
	end

	zlicense(src .. "/LICENSE")
	zlicense(src .. "/NOTICE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged files (upstream's test suite starts a scheduler on
		-- network ports; Arch Linux does not run it either).
		main = [[
			test -x "$ROOT/usr/lib/cups/backend/ipp"
			test -x "$ROOT/usr/lib/cups/backend/usb"
			grep -q '^User 209' "$ROOT/etc/cups/cups-files.conf"
			test -f "$ROOT/usr/lib/systemd/system/cups.service"
			test -f "$ROOT/usr/lib/systemd/system/cups.socket"
			test -f "$ROOT/usr/lib/sysusers.d/cups.conf"
			grep -q 'pam_unix' "$ROOT/etc/pam.d/cups"
			readelf -d "$ROOT/usr/bin/cupsd" | grep -q 'libavahi-client'
			ls "$ROOT"/usr/share/man/man8/cupsd.8* >/dev/null
		]],
		libs = [[
			test -e "$ROOT/usr/lib/libcups.so.2"
			readelf -d "$ROOT/usr/lib/libcups.so.2" | grep -q 'libgnutls'
		]],
		dev = [[
			"$ROOT/usr/bin/cups-config" --version | grep -F "$VER"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" cups
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
