local version = ZOI.VERSION or "0.23.0"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Fedora's sources file
-- (sha512), and the tarball is checked against its signature, made with
-- one of the keys Arch Linux lists (Victor Toso; the committed key is
-- the one @main/spice checks with).
local sha512 =
	"ab7e6ad34d5fa8ff7aa56f26307bf20f08a3b265713a37a08588d59f224e521f602a4f43084a95f7fa32a6aa67d09f5126a6c5a01412346b8044fea6d91dad30"
-- Victor Toso de Carvalho, who signs this release.
local signing_keys = { "206D3B352F566F3B0E6572E997D9123DE37A484F" }

-- The SPICE guest agent, as Arch Linux builds it: spice-vdagentd (the
-- system daemon, socket-activated by systemd when the virtio port of a
-- SPICE display appears, with its udev rule and tmpfiles entry; sessions
-- tracked through logind) and spice-vdagent (the session agent, started
-- through XDG autostart) for copy and paste between host and guest,
-- file transfer, the mouse in client mode and display configuration.
-- The session agent uses GTK 3 for the clipboard and Xlib (XRandR,
-- Xinerama, XFixes) for the rest: on Parlex's Wayland sessions it runs on
-- Xwayland, so the clipboard is shared through it, while resizing the
-- display from the host needs an X session (KWin has no SPICE support).
-- The daemon's options live in /etc/conf.d/spice-vdagentd, as Arch
-- Linux sets them. Upstream's tests run in test(), as Arch Linux's
-- check() runs them, without test-session-info (which needs a logind
-- session; Arch Linux removes it too).

metadata({
	name = "vdagent",
	repo = "main/spice",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Spice agent for Linux guests",
	website = "https://www.spice-space.org/",
	git = "https://gitlab.freedesktop.org/spice/linux/vd_agent",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Red Hat and the SPICE contributors",
		website = "https://www.spice-space.org/",
	},
	bins = { "spice-vdagent", "spice-vdagentd" },
	backup = { "${usrroot}/etc/conf.d/spice-vdagentd" },
	replaces = { "@main/spice-vdagent<=0.23.0" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "spice-vdagent" },
		hints = { dnf = "spice-vdagent", pacman = "spice-vdagent", apt = "spice-vdagent" },
	},
	tags = { "c", "virtualization", "spice", "guest", "daemon" },
	sources = {
		{
			url = "https://www.spice-space.org/download/releases/spice-vdagent-" .. version .. ".tar.bz2",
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
					"zoi:@core/alsa/lib:dev",
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/dbus",
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/libdrm",
					"zoi:@core/libpciaccess:dev",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/procps-ng",
					"zoi:@core/systemd",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxfixes:dev",
					"zoi:@core/xorg/libxinerama:dev",
					"zoi:@core/xorg/libxrandr:dev",
					"zoi:@main/gnome/gtk3:dev",
					"zoi:@main/spice/protocol",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/alsa/lib",
			"zoi:@core/dbus",
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/libdrm",
			"zoi:@core/libpciaccess",
			"zoi:@core/systemd:libs",
			"zoi:@core/xorg/libx11",
			"zoi:@core/xorg/libxfixes",
			"zoi:@core/xorg/libxinerama",
			"zoi:@core/xorg/libxrandr",
			"zoi:@main/gnome/gtk3",
		},
	},
})

local src = "spice-vdagent-" .. version

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			# As Arch Linux: without the test that needs a logind session,
			# and with its paths (/etc/conf.d, programs in /usr/bin).
			sed -i '/check_PROGRAMS += tests\/test-session-info/d' Makefile.am
			sed -i 's|/etc/sysconfig/spice-vdagentd|/etc/conf.d/spice-vdagentd|
				s|/usr/sbin/spice-vdagentd|/usr/bin/spice-vdagentd|' data/spice-vdagentd.service
			sed -i 's|/etc/sysconfig/spice-vdagentd|/etc/conf.d/spice-vdagentd|' data/spice-vdagentd.1.in
			grep -q '/etc/conf.d/spice-vdagentd' data/spice-vdagentd.service
			autoreconf -fi
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--sysconfdir=/etc",
			"--localstatedir=/var",
			"--sbindir=/usr/bin",
			"--with-session-info=systemd",
			"--with-init-script=systemd",
			"--with-gtk=yes",
		})
		autotools.make(src)
	end)
end

function package()
	autotools.install(src)
	-- The daemon's options, as Arch Linux ships them.
	sh.run([[
		install -dm755 "$ROOT/etc/conf.d"
		echo 'SPICE_VDAGENTD_EXTRA_ARGS=""' > "$ROOT/etc/conf.d/spice-vdagentd"
	]])
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests (as Arch Linux's check()), then the staged daemon,
	-- agent and the files that start them.
	sh.run(
		[[
		make -C "$SRC" check
		test -x "$ROOT/usr/bin/spice-vdagentd"
		readelf -d "$ROOT/usr/bin/spice-vdagent" | grep -q 'libgtk-3'
		readelf -d "$ROOT/usr/bin/spice-vdagentd" | grep -q 'libsystemd'
		grep -q 'ExecStart=/usr/bin/spice-vdagentd' "$ROOT/usr/lib/systemd/system/spice-vdagentd.service"
		grep -q 'EnvironmentFile=-/etc/conf.d/spice-vdagentd' "$ROOT/usr/lib/systemd/system/spice-vdagentd.service"
		test -f "$ROOT/usr/lib/systemd/system/spice-vdagentd.socket"
		test -f "$ROOT/usr/lib/udev/rules.d/70-spice-vdagentd.rules"
		test -f "$ROOT/usr/lib/tmpfiles.d/spice-vdagentd.conf"
		test -f "$ROOT/etc/xdg/autostart/spice-vdagent.desktop"
	]],
		{ SRC = src }
	)
	return true
end
