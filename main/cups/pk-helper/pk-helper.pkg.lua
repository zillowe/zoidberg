local version = ZOI.VERSION or "0.2.7"
local meson = REQUIRE("meson")
local sh = REQUIRE("sh")
-- Upstream's release tarball, as Arch Linux downloads it; the hash matches
-- Alpine Linux's APKBUILD and Fedora's sources file (sha512). Upstream
-- signs nothing.
local sha512 =
	"8f1d5dce73a52552d00eb3f54b39e03ca7ae711a0591572a25bd8926e228457628f1ee7e6ae89bda1b0ef473f860ad85bff9036ca1bc244d2cbda530bab96d40"

-- The D-Bus helper that lets printer settings (GNOME Settings' Printers
-- panel, system-config-printer, KDE's print-manager) change CUPS through
-- polkit authorizations instead of CUPS's own authentication, as Arch Linux
-- builds it.

metadata({
	name = "pk-helper",
	repo = "main/cups",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Helper that lets printer settings change CUPS with polkit authorization",
	website = "https://www.freedesktop.org/wiki/Software/cups-pk-helper/",
	git = "https://github.com/vuntz/cups-pk-helper",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Vincent Untz and the cups-pk-helper contributors",
		website = "https://www.freedesktop.org/wiki/Software/cups-pk-helper/",
	},
	replaces = { "@main/cups-pk-helper<=0.2.7" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "cups-pk-helper", pacman = "cups-pk-helper", apt = "cups-pk-helper" },
	},
	tags = { "c", "dbus", "printing", "polkit" },
	sources = {
		{
			url = "https://www.freedesktop.org/software/cups-pk-helper/releases/cups-pk-helper-" .. version .. ".tar.xz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/polkit",
					"zoi:@main/cups:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/polkit",
			"zoi:@main/cups:libs",
		},
	},
})

local src = "cups-pk-helper-" .. version

function build()
	meson.setup(src, "build", {})
	meson.compile("build")
end

function package()
	meson.install("build")
	zlicense(src .. "/COPYING")
end

function test()
	sh.run([[
		test -x "$ROOT/usr/lib/cups-pk-helper-mechanism"
		test -f "$ROOT/usr/share/dbus-1/system.d/org.opensuse.CupsPkHelper.Mechanism.conf"
		test -f "$ROOT/usr/share/dbus-1/system-services/org.opensuse.CupsPkHelper.Mechanism.service"
		test -f "$ROOT/usr/share/polkit-1/actions/org.opensuse.cupspkhelper.mechanism.policy"
	]])
	return true
end
