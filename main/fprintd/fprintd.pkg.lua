local version = ZOI.VERSION or "1.94.5"
local meson = REQUIRE("meson")
local sh = REQUIRE("sh")
-- GitLab's archive of the v1.94.5 tag; the hash matches Alpine Linux's
-- APKBUILD and Fedora's sources file (sha512). Arch Linux builds the git
-- tag signed by Marco Trevisan (D4C501DA48EB797A081750939449C2F50996635F),
-- which needs a checkout.
local sha512 =
	"ee71d1d8cfea99fb6711bd4039011702a1f31c59a23d13423fca8be17b43b29bf7a7434e0baf598f2d4bfefd42c08f2f7e3c6ebdf371d53aa9d6b7963d4732dc"

-- The D-Bus service for fingerprint readers (GNOME Settings, KDE's user
-- manager, GDM and SDDM logins through pam_fprintd), as Arch Linux builds
-- it: the PAM module in /usr/lib/security, systemd units, the manual pages
-- and the gtk-doc reference of the D-Bus API. Upstream's tests are not run
-- (they need python-dbusmock, PyGObject, PyCairo and pam_wrapper, not
-- packaged yet), so Arch's cherry-picked test fix is not needed either.
-- Enable fingerprint login by adding pam_fprintd.so to the PAM stack
-- (/etc/pam.d/system-local-login or the display manager's file).

metadata({
	name = "fprintd",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "D-Bus service to access fingerprint readers",
	website = "https://fprint.freedesktop.org/",
	git = "https://gitlab.freedesktop.org/libfprint/fprintd",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The fprint project",
		website = "https://fprint.freedesktop.org/",
	},
	bins = { "fprintd-delete", "fprintd-enroll", "fprintd-list", "fprintd-verify" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "fprintd-enroll" },
		hints = { dnf = "fprintd", pacman = "fprintd", apt = "fprintd" },
	},
	tags = { "c", "daemon", "dbus", "fingerprint", "pam" },
	sources = {
		{
			url = "https://gitlab.freedesktop.org/libfprint/fprintd/-/archive/v"
				.. version
				.. "/fprintd-v"
				.. version
				.. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/dbus",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gtk-doc",
					-- The manual pages (xsltproc and the DocBook stylesheets).
					"zoi:@core/docbook-xsl",
					"zoi:@core/libxslt",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pam",
					-- pod2man
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
					"zoi:@core/polkit",
					"zoi:@core/systemd",
					"zoi:@core/systemd:libs",
					"zoi:@main/libfprint:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/dbus",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/pam",
			"zoi:@core/polkit",
			"zoi:@core/systemd",
			"zoi:@core/systemd:libs",
			"zoi:@main/libfprint",
		},
	},
})

local src = "fprintd-v" .. version

function build()
	-- pod2man is in Perl's script directory, which only login shells have
	-- on PATH.
	sh.run([[printf "[binaries]\npod2man = '/usr/bin/core_perl/pod2man'\n" > pod2man.ini]])
	meson.setup(src, "build", {
		"--native-file=pod2man.ini",
		"-Dgtk_doc=true",
		"-Dpam=true",
		"-Dpam_modules_dir=/usr/lib/security",
		"-Dman=true",
	})
	meson.compile("build")
end

function package()
	meson.install("build")
	zlicense(src .. "/COPYING")
end

function test()
	sh.run([[
		test -x "$ROOT/usr/lib/fprintd"
		test -x "$ROOT/usr/bin/fprintd-enroll"
		readelf -d "$ROOT/usr/lib/fprintd" | grep -q 'libfprint-2'
		test -e "$ROOT/usr/lib/security/pam_fprintd.so"
		test -f "$ROOT/usr/lib/systemd/system/fprintd.service"
		test -f "$ROOT/usr/share/dbus-1/system.d/net.reactivated.Fprint.conf"
		test -f "$ROOT/usr/share/polkit-1/actions/net.reactivated.fprint.device.policy"
		ls "$ROOT"/usr/share/man/man1/fprintd.1* >/dev/null
	]])
	return true
end
