local version = ZOI.VERSION or "1.58.1"
local sha512 = "24e0d5d51bcc5fd59e83bade6cec24f375fb12db3bacbaa43fbc85cc4bed9d14ba0ce69ef90cee55bc771e6c704ae3b2db16eda41c5c73b2c6ced1ba2816d80b"
-- Upstream publishes the release tarball on its GitLab releases page,
-- unsigned (Arch Linux builds the signed git tag instead, which needs a
-- checkout). The tarball, which also carries the prebuilt manual pages, is
-- pinned by hash, which matches Gentoo's Manifest (sha512).

-- As Arch Linux's networkmanager pkgbase: `main` is the daemon and its
-- command-line clients (Arch's networkmanager) and `libs` the client library
-- libnm (Arch's libnm). Arch's nm-cloud-setup and networkmanager-docs are
-- not built.
metadata({
	name = "networkmanager",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Network connection manager and user applications",
	website = "https://networkmanager.dev/",
	git = "https://gitlab.freedesktop.org/NetworkManager/NetworkManager",
	-- NetworkManager wants to move to LGPL only, but there is still GPL
	-- code left (as Arch Linux lists it).
	license = "LGPL-2.1-or-later AND GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The NetworkManager developers",
		website = "https://networkmanager.dev/",
	},
	bins = {
		"NetworkManager",
		"nm-online",
		"nmcli",
		"nmtui",
		"nmtui-connect",
		"nmtui-edit",
		"nmtui-hostname",
	},
	-- Binaries of sub-packages other than the ones above.
	sub_bins = {
		libs = {},
	},
	sub_provides = {
		libs = { "libnm.so" },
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
			commands = { "nmcli" },
			hints = { dnf = "NetworkManager", pacman = "networkmanager" },
		},
		libs = {
			libs = { "libnm.so.0" },
			hints = { dnf = "NetworkManager-libnm", pacman = "libnm" },
		},
	},
	sub_packages = { "main", "libs" },
	main_subs = { "main" },
	sub_backup = {
		main = {
			"${usrroot}/etc/NetworkManager/NetworkManager.conf",
		},
	},
	tags = { "c", "daemon", "networking", "wireless" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/audit",
					"zoi:@core/bash-completion",
					"zoi:@core/curl",
					"zoi:@core/dbus",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					-- glib-mkenums and gdbus-codegen.
					"zoi:@core/glib2:devel",
					"zoi:@core/jansson",
					"zoi:@core/libndp",
					"zoi:@core/libpsl",
					"zoi:@core/linux-api-headers",
					"zoi:@core/meson",
					"zoi:@core/newt",
					"zoi:@core/ninja",
					"zoi:@core/nspr",
					"zoi:@core/nss",
					"zoi:@core/patch",
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
					-- pppd headers, for the PPP plugin.
					"zoi:@core/ppp",
					"zoi:@core/python",
					"zoi:@core/readline",
					"zoi:@core/slang",
					"zoi:@core/systemd",
					"zoi:@core/systemd:libs",
					"zoi:@core/tar",
					"zoi:@core/util-linux",
					"zoi:@core/util-linux:libs",
					"zoi:@core/xz",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
		sub_packages = {
			-- Arch Linux's libmm-glib, libteam, libbpf and
			-- mobile-broadband-provider-info are left out: ModemManager,
			-- teamd and the CLAT (BPF) support are not built (see build()).
			main = {
				required = {
					"zoi:@core/audit",
					"zoi:@core/bash",
					"zoi:@core/curl",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2:main",
					"zoi:@core/glibc",
					"zoi:@core/iproute2",
					"zoi:@core/jansson",
					"zoi:@core/libndp",
					"zoi:@core/libpsl",
					"zoi:@core/networkmanager:libs",
					"zoi:@core/newt",
					"zoi:@core/nspr",
					"zoi:@core/nss",
					"zoi:@core/readline",
					"zoi:@core/slang",
					"zoi:@core/systemd:libs",
					"zoi:@core/util-linux:libs",
					"zoi:@core/wpa_supplicant",
				},
				-- Arch Linux's optional bluez, dhcpcd, dnsmasq, firewalld,
				-- libnvme, modemmanager, openresolv, pacrunner and polkit are
				-- left out: Zoidberg has none of them yet.
				optional = {
					"zoi:@core/iptables: connection sharing",
					"zoi:@core/iwd: wpa_supplicant alternative",
					"zoi:@core/nftables: connection sharing",
					"zoi:@core/ppp: dialup connection support",
				},
			},
			libs = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2:main",
					"zoi:@core/glibc",
					"zoi:@core/nspr",
					"zoi:@core/nss",
					"zoi:@core/systemd:libs",
					"zoi:@core/util-linux:libs",
				},
			},
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

-- The files Arch Linux moves from networkmanager to libnm.
local libs_files = [[
	usr/include/libnm
	usr/lib/libnm.so
	usr/lib/libnm.so.0
	usr/lib/libnm.so.0.1.0
	usr/lib/nm-libnm-helper
	usr/lib/pkgconfig/libnm.pc
]]

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://gitlab.freedesktop.org/NetworkManager/NetworkManager/-/releases/$VER/downloads/NetworkManager-$VER.tar.xz" \
			-o "NetworkManager-$VER.tar.xz"
		echo "$SHA512  NetworkManager-$VER.tar.xz" | sha512sum -c -
		tar -xf "NetworkManager-$VER.tar.xz"
		cd "NetworkManager-$VER"
		# Upstream's fix for the unit tests with GLib >= 2.89.3, as Arch Linux.
		patch -Np1 -i "$PKGLUADIR/patches/0001-libnm-glib-aux-rename-_s1-variable-to-avoid-shadowing.patch"
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux's PKGBUILD (arch-meson), except where
	-- Zoidberg lacks a dependency:
	-- - polkit=false: no polkit (only root can change the configuration;
	--   Arch lets the wheel group do it without authentication);
	-- - introspection=false, vapi=false, docs=false: no
	--   gobject-introspection, vala or gtk-doc. The manual pages are the
	--   prebuilt ones from the release tarball;
	-- - modem_manager=false: no ModemManager (libmm-glib);
	-- - teamdctl=false: no libteam;
	-- - nbft=false: no libnvme;
	-- - clat=false, ebpf=false: the CLAT (464XLAT) support compiles BPF
	--   programs with clang, which this build does not pull in;
	-- - nm_cloud_setup=false: Arch's separate nm-cloud-setup is not built.
	-- The firmware directory is the usrmerged one.
	cmd(
		[[
		meson setup \
			--prefix /usr \
			--libexecdir lib \
			--sbindir bin \
			--buildtype plain \
			--auto-features enabled \
			--wrap-mode nodownload \
			-D b_pie=true \
			-D python.bytecompile=1 \
			-D dist_version="$VER" \
			-D session_tracking_consolekit=false \
			-D session_tracking=systemd \
			-D suspend_resume=systemd \
			-D polkit=false \
			-D selinux=false \
			-D systemd_journal=true \
			-D libaudit=yes \
			-D kernel_firmware_dir=/usr/lib/firmware \
			-D iwd=true \
			-D ppp=true \
			-D modem_manager=false \
			-D ofono=false \
			-D teamdctl=false \
			-D ovs=true \
			-D nmcli=true \
			-D nmtui=true \
			-D nm_cloud_setup=false \
			-D bluez5_dun=false \
			-D ebpf=false \
			-D clat=false \
			-D nbft=false \
			-D config_plugins_default=keyfile \
			-D ifcfg_rh=false \
			-D ifupdown=false \
			-D netconfig=no \
			-D config_dns_rc_manager_default=symlink \
			-D crypto=nss \
			-D readline=libreadline \
			-D introspection=false \
			-D vapi=false \
			-D docs=false \
			-D man=true \
			-D qt=false \
			-D more_asserts=no \
			-D more_logging=false \
			"NetworkManager-$VER" build
		meson compile -C build
		# Arch Linux's check(). The build sandbox has no kernel modules
		# (bonding, macvtap) for test-link-linux, and no python-dbus for
		# NetworkManager's mock service the libnm client tests talk to:
		# those may fail, every other test must pass.
		NMTST_FORCE_REAL_ROOT=1 meson test -C build --print-errorlogs || true
		python3 - build/meson-logs/testlog.json <<'EOF'
import json, sys
allowed = (
    "platform/test-link-linux",
    "tests/test-nm-client",
    "tests/test-remote-settings-client",
    "tests/test-secret-agent",
    "check-local-tests-client",
)
failed = []
with open(sys.argv[1]) as log:
    for line in log:
        test = json.loads(line)
        if test["result"] in ("OK", "SKIP", "EXPECTEDFAIL"):
            continue
        if not test["name"].endswith(allowed):
            failed.append(test["name"])
if failed:
    sys.exit("failed tests: " + ", ".join(failed))
EOF
	]],
		opts
	)
end

function package(args)
	local sub = (args and args.sub) or "main"
	local env = { LIBS_FILES = libs_files }
	for k, v in pairs(opts.env) do
		env[k] = v
	end
	local sub_opts = { check = true, env = env }

	-- Install into a scratch root and keep the files of this sub-package,
	-- so each sub-package can be built on its own.
	if sub == "main" or sub == "" then
		cmd(
			[[
			TMP_DIR="$(mktemp -d)"
			meson install -C build --no-rebuild --destdir "$TMP_DIR"
			cd "$TMP_DIR"
			for f in $LIBS_FILES; do
				rm -rf "$f"
			done
			rmdir usr/include 2>/dev/null || true

			# As Arch Linux: the Open vSwitch drop-in is not shipped (it makes
			# NetworkManager.service want ovsdb-server.service).
			rm -f usr/lib/systemd/system/NetworkManager.service.d/NetworkManager-ovs.conf
			rmdir usr/lib/systemd/system/NetworkManager.service.d 2>/dev/null || true

			# As Arch Linux: the configuration directories and an empty
			# NetworkManager.conf (Arch's connectivity check against
			# archlinux.org is not configured).
			install -d etc/NetworkManager/conf.d etc/NetworkManager/dnsmasq.d
			install -dm700 etc/NetworkManager/system-connections
			printf '%s\n' \
				'# Configuration file for NetworkManager.' \
				'# See "man 5 NetworkManager.conf" for details.' \
				>etc/NetworkManager/NetworkManager.conf
			chmod 644 etc/NetworkManager/NetworkManager.conf

			# Restore the empty directory, as Arch Linux.
			install -d usr/lib/NetworkManager/dispatcher.d/no-wait.d

			mkdir -p "$ROOT"
			cp -a . "$ROOT/"
			cd /
			rm -rf "$TMP_DIR"
		]],
			sub_opts
		)
	elseif sub == "libs" then
		cmd(
			[[
			TMP_DIR="$(mktemp -d)"
			meson install -C build --no-rebuild --destdir "$TMP_DIR"
			cd "$TMP_DIR"
			for f in $LIBS_FILES; do
				if [ -e "$f" ] || [ -L "$f" ]; then
					mkdir -p "$ROOT/$(dirname "$f")"
					cp -a "$f" "$ROOT/$f"
				fi
			done
			cd /
			rm -rf "$TMP_DIR"
		]],
			sub_opts
		)
	end

	-- Every sub-package carries the license.
	zlicense("NetworkManager-" .. version .. "/COPYING")
	zlicense("NetworkManager-" .. version .. "/COPYING.LGPL")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "libs" then
		cmd(
			[[
			test -e "$ROOT/usr/lib/libnm.so.0"
			test -f "$ROOT/usr/include/libnm/NetworkManager.h"
			test -f "$ROOT/usr/lib/pkgconfig/libnm.pc"
			nm -D --defined-only "$ROOT/usr/lib/libnm.so.0" | grep -qw nm_client_new
		]],
			opts
		)
	else
		-- libnm is the libs sub-package; take it from the build tree.
		cmd(
			[[
			test -x "$ROOT/usr/bin/NetworkManager"
			test -x "$ROOT/usr/bin/nmtui"
			test -f "$ROOT/usr/lib/systemd/system/NetworkManager.service"
			test -f "$ROOT/usr/share/dbus-1/system.d/org.freedesktop.NetworkManager.conf"
			test -f "$ROOT/usr/share/man/man1/nmcli.1"
			"$ROOT/usr/bin/NetworkManager" --version | grep -qF "$VER"
			LD_LIBRARY_PATH="$PWD/build/src/libnm-client-impl" \
				"$ROOT/usr/bin/nmcli" --version | grep -qF "$VER"
		]],
			opts
		)
	end
	return true
end
