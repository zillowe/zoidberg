local version = ZOI.VERSION or "0.9.11"
local meson = REQUIRE("meson")
local sh = REQUIRE("sh")
-- GitLab's archive of the 0.9.11 tag, as Arch Linux downloads it. Upstream
-- signs nothing; the hash matches Alpine Linux's APKBUILD and Fedora's
-- sources file (sha512).
local sha512 =
	"96e4cbb6a2fda4e0d22e8fcdd37678422bf1dad011ad79774a9bd7697629b82402d36a40873cb99bf290fe6e44e3f9183b05bb621e51da1ce545a4f0180a8fc7"

-- The Thunderbolt 3 and USB4 device manager (boltd and boltctl) that GNOME
-- Settings and KDE's plasma-thunderbolt use, as Arch Linux builds it, with
-- the manual pages (asciidoc) and upstream's tests (umockdev). boltd keeps
-- its database in /var/lib/boltd, which the unit's StateDirectory creates.

metadata({
	name = "bolt",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Thunderbolt 3 and USB4 device manager",
	website = "https://gitlab.freedesktop.org/bolt/bolt",
	git = "https://gitlab.freedesktop.org/bolt/bolt",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Christian Kellner and the bolt contributors",
		website = "https://gitlab.freedesktop.org/bolt/bolt",
	},
	bins = { "boltctl" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "boltctl" },
		hints = { dnf = "bolt", pacman = "bolt", apt = "bolt" },
	},
	tags = { "c", "daemon", "dbus", "thunderbolt", "hardware" },
	sources = {
		{
			url = "https://gitlab.freedesktop.org/bolt/bolt/-/archive/" .. version .. "/bolt-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- The manual pages.
					"zoi:@core/asciidoc",
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/polkit",
					"zoi:@core/python",
					"zoi:@core/systemd",
					"zoi:@core/systemd:libs",
					-- upstream's tests
					"zoi:@core/umockdev:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/polkit",
			"zoi:@core/systemd",
			"zoi:@core/systemd:libs",
		},
	},
})

local src = "bolt-" .. version

function build()
	meson.setup(src, "build", { "-Dman=true" })
	meson.compile("build")
end

function package()
	meson.install("build")
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests (as Arch Linux runs them), then the staged files.
	meson.test("build")
	sh.run(
		[[
		"$ROOT/usr/bin/boltctl" --version | grep -F "$VER"
		test -x "$ROOT/usr/lib/boltd"
		test -f "$ROOT/usr/lib/systemd/system/bolt.service"
		test -f "$ROOT/usr/share/dbus-1/system.d/org.freedesktop.bolt.conf"
		ls "$ROOT"/usr/lib/udev/rules.d/*bolt.rules >/dev/null
		ls "$ROOT"/usr/share/man/man1/boltctl.1* >/dev/null
	]],
		{ VER = version }
	)
	return true
end
