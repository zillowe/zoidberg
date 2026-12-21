local version = ZOI.VERSION or "0.1.9"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (GitHub release asset); the hash matches
-- Alpine Linux's APKBUILD and Fedora's sources file (sha512). Upstream
-- signs nothing (Arch Linux builds the git tag).
local sha512 =
	"531b1b80fcf003def0b81ab6191f40c4b1cc01f4b984df05a5fec0eee2fd70183f80d4309e89636a5b317a54654fd34539be29201a17a0ed6e8e72794bf716da"

-- The filtering D-Bus proxy Flatpak puts between sandboxed applications
-- and the session and system buses, as Arch Linux builds it: the program
-- and its manual page (DocBook through xsltproc). Upstream's tests run in
-- test(), as Arch Linux's check() runs them.

metadata({
	name = "xdg-dbus-proxy",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Filtering proxy for D-Bus connections",
	website = "https://github.com/flatpak/xdg-dbus-proxy",
	git = "https://github.com/flatpak/xdg-dbus-proxy",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Alexander Larsson and the Flatpak contributors",
		website = "https://github.com/flatpak/xdg-dbus-proxy",
	},
	bins = { "xdg-dbus-proxy" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "xdg-dbus-proxy" },
		hints = { dnf = "xdg-dbus-proxy", pacman = "xdg-dbus-proxy", apt = "xdg-dbus-proxy" },
	},
	tags = { "c", "dbus", "sandbox", "flatpak" },
	sources = {
		{
			url = "https://github.com/flatpak/xdg-dbus-proxy/releases/download/"
				.. version
				.. "/xdg-dbus-proxy-"
				.. version
				.. ".tar.xz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- The manual page (xsltproc and the DocBook stylesheets).
					"zoi:@core/docbook-xml",
					"zoi:@core/docbook-xsl",
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/libxslt",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glib2",
			"zoi:@core/glibc",
		},
	},
})

local src = "xdg-dbus-proxy-" .. version

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Dman=enabled", "-Dtests=true" })
		meson.compile("build")
	end)
end

function package()
	meson.install("build")
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests (as Arch Linux's check()), then the staged program.
	meson.test("build")
	sh.run(
		[[
		"$ROOT/usr/bin/xdg-dbus-proxy" --version | grep -F "$VER"
		"$ROOT/usr/bin/xdg-dbus-proxy" --help | grep -q -- '--filter'
		ls "$ROOT"/usr/share/man/man1/xdg-dbus-proxy.1* >/dev/null
	]],
		{ VER = version }
	)
	return true
end
