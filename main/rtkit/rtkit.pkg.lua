local version = ZOI.VERSION or "0.14"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitLab's archive of the v0.14 tag; the hash matches Fedora's sources file
-- and Gentoo's Manifest. Arch Linux builds the signed git tag, which needs a
-- checkout; the archive itself is not signed.
local sha512 =
	"ad2cf2b850536ed8e9d03768ce5073fa42da0b1244ea1e70705b9244513b87512918549b8657a4a2132345c8b74e9dc452eca628bb252b1a621a7ab7ccb38c7b"

-- As Arch Linux builds it: rtkit-daemon with libsystemd (sd-daemon), its
-- systemd unit, D-Bus policy, service and interface, polkit actions, the
-- rtkitctl tool and its manual page, without the installed tests, and with
-- Arch's patch (patches/) that locks the rtkit user's account. The rtkit
-- user comes from usr/lib/sysusers.d/rtkit.conf (systemd's hooks); D-Bus
-- starts the daemon on demand (PipeWire asks it for realtime priority).
-- The introspection data is compiled in with xxd (from vim), as Arch.

metadata({
	name = "rtkit",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "RealtimeKit: D-Bus service that hands out realtime scheduling to user processes",
	website = "https://gitlab.freedesktop.org/pipewire/rtkit",
	git = "https://gitlab.freedesktop.org/pipewire/rtkit",
	-- As Arch Linux: the daemon GPL-3.0, rtkit.c/rtkit.h (the client
	-- helpers) MIT.
	license = "GPL-3.0-or-later AND MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Lennart Poettering and the PipeWire developers",
		website = "https://gitlab.freedesktop.org/pipewire/rtkit",
	},
	bins = { "rtkitctl" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "rtkitctl" },
		hints = { dnf = "rtkit", pacman = "rtkit", apt = "rtkit" },
	},
	tags = {
		"c",
		"daemon",
		"dbus",
		"realtime",
		"audio",
	},
	sources = {
		{
			url = "https://gitlab.freedesktop.org/pipewire/rtkit/-/archive/v"
				.. version
				.. "/rtkit-v"
				.. version
				.. ".tar.bz2",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- The D-Bus policy and service directories.
					"zoi:@core/dbus",
					"zoi:@core/gcc",
					"zoi:@core/libcap",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					-- The polkit action directory.
					"zoi:@core/polkit",
					-- libsystemd, and the unit and sysusers directories.
					"zoi:@core/systemd",
					-- xxd, for the compiled-in introspection data.
					"zoi:@core/vim",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/dbus",
			"zoi:@core/glibc",
			"zoi:@core/libcap",
			"zoi:@core/polkit",
			"zoi:@core/systemd",
			"zoi:@core/systemd:libs",
		},
	},
})

local src = "rtkit-v" .. version

function prepare()
	once.run("prepared", function()
		sh.run([[
			for p in "$PKGLUADIR"/patches/*.patch; do
				patch -d "$SRC" -Np1 -i "$p"
			done
		]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dinstalled_tests=false",
			"-Dlibsystemd=enabled",
		})
		meson.compile("build")
	end)
end

function package()
	meson.install("build")

	zlicense(src .. "/LICENSE")
	-- As Arch Linux: the MIT notice of rtkit.c, for the client helpers.
	sh.run([[
		sed -n '4,25p' "$SRC/rtkit.c" > LICENSE.MIT
		grep -q 'Permission is hereby granted' LICENSE.MIT
	]], { SRC = src })
	zlicense("LICENSE.MIT")
end

function test()
	-- Upstream has no tests that run without the daemon on the system bus:
	-- the staged daemon, its user, unit and D-Bus files, and rtkitctl.
	sh.run([[
		test -x "$ROOT/usr/lib/rtkit-daemon"
		grep -q '^u!' "$ROOT/usr/lib/sysusers.d/rtkit.conf"
		test -f "$ROOT/usr/lib/systemd/system/rtkit-daemon.service"
		test -f "$ROOT/usr/share/dbus-1/system-services/org.freedesktop.RealtimeKit1.service"
		test -f "$ROOT/usr/share/polkit-1/actions/org.freedesktop.RealtimeKit1.policy"
		readelf -d "$ROOT/usr/lib/rtkit-daemon" | grep -q 'libsystemd'
		test -x "$ROOT/usr/bin/rtkitctl"
	]])
	return true
end
