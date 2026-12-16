local version = ZOI.VERSION or "1.16.6"
local sha512 =
	"9cba4fa22f58736e2c783b1a7b67f0515ebc2d63fab10ce11a324d5843553a9e6a19022de91e4714754377abb12be7d2c101e35a1564f964fa0e23f51e18e48c"
-- Release signing key (Simon McVittie), matching Arch Linux's validpgpkeys.
-- Releases are signed by its subkey 7A073AD1AE694FA25BFF62E5235C099D3EB33076.
local signing_key = "DA98F25C0871C49A59EAFF2C4DE8FF2A63C7CC90"
-- libdbus-1.so.3 names its private symbols' version after the release
-- (LIBDBUS_PRIVATE_<version>). Only dbus's own programs use them, yet every
-- update trips CI's ABI check: put [abi-break] in the update's commit message;
-- nothing needs a rebuild.

metadata({
	name = "dbus",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Freedesktop.org message bus system",
	website = "https://www.freedesktop.org/wiki/Software/dbus/",
	license = "AFL-2.1 OR GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The D-Bus developers",
		website = "https://gitlab.freedesktop.org/dbus/dbus",
	},
	bins = {
		"dbus-cleanup-sockets",
		"dbus-daemon",
		"dbus-launch",
		"dbus-monitor",
		"dbus-run-session",
		"dbus-send",
		"dbus-test-tool",
		"dbus-update-activation-environment",
		"dbus-uuidgen",
	},
	provides = { "libdbus" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libdbus-1.so.3" },
		hints = { dnf = "dbus-libs", pacman = "dbus" },
	},
	tags = { "c", "daemon", "library", "dbus", "ipc" },
	sources = {
		{
			url = "https://dbus.freedesktop.org/releases/dbus/dbus-" .. version .. ".tar.xz",
			sha512 = sha512,
			sig = ".asc",
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/audit",
					"zoi:@core/docbook-xsl",
					"zoi:@core/expat",
					"zoi:@core/gcc",
					"zoi:@core/libcap-ng",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/systemd",
					"zoi:@core/tar",
					"zoi:@core/xmlto",
					"zoi:@core/xz",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/audit",
			"zoi:@core/expat",
			"zoi:@core/glibc",
			"zoi:@core/libcap-ng",
			"zoi:@core/systemd:libs",
		},
	},
})

local opts = { check = true, env = { VER = version } }

function prepare()
	-- 0001: upstream commit 2cb5882d (lock the dbus system account), as Arch.
	-- 0002: Arch's tweaks (no legacy config, no packaged runstatedir, the
	--       message bus user gets the fixed UID 81).
	cmd(
		[[
		cd "dbus-$VER"
		patch -Np1 -i "$PKGLUADIR/patches/0001-systemd-create-locked-dbus-user-if-possible.patch"
		patch -Np1 -i "$PKGLUADIR/patches/0002-Arch-Linux-tweaks.patch"
	]],
		opts
	)
end

function build()
	-- Options as Arch. The API documentation (doxygen, ducktype, Qt help) is
	-- Arch's separate dbus-docs package and is not built; the man pages are.
	cmd(
		[[
		meson setup "dbus-$VER" build \
			--prefix=/usr \
			--libexecdir=lib \
			--sbindir=bin \
			--buildtype=plain \
			--wrap-mode=nodownload \
			-Db_pie=true \
			-Dapparmor=disabled \
			-Ddbus_user=dbus \
			-Dkqueue=disabled \
			-Dlaunchd=disabled \
			-Drelocation=disabled \
			-Dselinux=disabled \
			-Dx11_autolaunch=disabled \
			-Dlibaudit=enabled \
			-Dsystemd=enabled \
			-Dxml_docs=enabled \
			-Ddoxygen_docs=disabled \
			-Dducktype_docs=disabled \
			-Dqt_help=disabled \
			-Dmodular_tests=disabled \
			-Dinstalled_tests=false
		meson compile -C build -j"$(nproc)"
	]],
		opts
	)
end

function package()
	-- dbus-broker (provides "dbus-units") owns dbus.service, as Arch's
	-- dbus-broker-units; dbus keeps dbus.socket, the daemon, the library and
	-- the tools. The dbus system user comes from usr/lib/sysusers.d/dbus.conf
	-- (created by systemd's sysusers hook).
	cmd(
		[[
		meson install -C build --destdir "$ROOT"
		rm -f "$ROOT"/usr/lib/systemd/system/dbus.service "$ROOT"/usr/lib/systemd/user/dbus.service
		rm -rf "$ROOT"/usr/share/doc/dbus
	]],
		opts
	)
	zcp("${pkgluadir}/hooks/dbus-reload.hook.yaml", "${pkgstore}/hooks/dbus-reload.hook.yaml")
	zlicense("dbus-" .. version .. "/COPYING")
	zlicense("dbus-" .. version .. "/LICENSES/AFL-2.1.txt")
	zlicense("dbus-" .. version .. "/LICENSES/GPL-2.0-or-later.txt")
	zdoc("dbus-" .. version .. "/NEWS")
	zdoc("dbus-" .. version .. "/README")
end

function test()
	cmd(
		[[
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/dbus-daemon" --version
	]],
		{ check = true }
	)
	return true
end
