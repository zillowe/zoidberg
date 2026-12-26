local version = ZOI.VERSION or "0.30"
local meson = REQUIRE("meson")
local sh = REQUIRE("sh")
-- GitLab's archive of the 0.30 tag (upstream publishes no other tarball and
-- signs nothing; Arch Linux builds the git tag). The hash matches Fedora's
-- sources file (sha512).
local sha512 =
	"91ff790aa7f9fb0004d112f9c2f28de55f9985d5fbed15ebf1d15722ff0c007ebc89407ba38e88016745162b0ca7058540ed276b372efbefdd6b2e23408c89dc"

-- The power profiles daemon GNOME and KDE Plasma talk to over D-Bus
-- (org.freedesktop.UPower.PowerProfiles), built as Arch Linux builds it
-- (configuration under /usr/share, as Arch's --sysconfdir).
--
-- Zoidberg's default provider of the power profiles D-Bus API: what Arch
-- Linux, GNOME and KDE expect. tuned's sub-package ppd (@main/tuned:ppd,
-- tuned-ppd) implements the same API on top of tuned; as in Fedora, the
-- two conflict (both own the D-Bus name, unit alias and powerprofilesctl).
--
-- As Arch Linux, upstream's integration tests run (python-dbusmock and
-- umockdev's typelib), and the bash and zsh completions are generated with
-- shtab by importing powerprofilesctl (PyGObject), as is its manual page,
-- with argparse-manpage.
-- powerprofilesctl needs PyGObject at run time (optional, as Arch Linux).

metadata({
	name = "power-profiles-daemon",
	repo = "main",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "Makes power profiles handling available over D-Bus",
	website = "https://gitlab.freedesktop.org/upower/power-profiles-daemon",
	git = "https://gitlab.freedesktop.org/upower/power-profiles-daemon",
	license = "GPL-3.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Bastien Nocera and the power-profiles-daemon contributors",
		website = "https://gitlab.freedesktop.org/upower/power-profiles-daemon",
	},
	bins = { "powerprofilesctl" },
	-- As Fedora: tuned-ppd provides the same D-Bus service.
	conflicts = { "tuned:ppd" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "powerprofilesctl" },
		hints = { dnf = "power-profiles-daemon", pacman = "power-profiles-daemon", apt = "power-profiles-daemon" },
	},
	tags = { "c", "daemon", "dbus", "power" },
	sources = {
		{
			-- GitLab there may send the archive with another compression, which
			-- fails the hash; Gentoo keeps the original.
			url = {
				"https://gitlab.freedesktop.org/upower/power-profiles-daemon/-/archive/"
					.. version
					.. "/power-profiles-daemon-"
					.. version
					.. ".tar.bz2",
				"https://distfiles.gentoo.org/distfiles/17/power-profiles-daemon-" .. version .. ".tar.bz2",
			},
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bash-completion",
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/libgudev",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/polkit",
					-- The completions and manual page: shtab and
					-- argparse-manpage import powerprofilesctl.
					"zoi:@core/python",
					"zoi:@core/python/shtab",
					"zoi:@main/python/argparse-manpage",
					"zoi:@core/systemd",
					-- The integration tests (Arch Linux's checkdepends).
					"zoi:@core/umockdev",
					"zoi:@main/python/pygobject",
					"zoi:@main/python/python-dbusmock",
					"zoi:@main/upower:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/libgudev",
			"zoi:@core/polkit",
			"zoi:@core/systemd",
			"zoi:@main/upower",
		},
		optional = {
			"zoi:@main/python/pygobject:for powerprofilesctl",
		},
	},
})

local src = "power-profiles-daemon-" .. version

function build()
	meson.setup(src, "build", {
		"--sysconfdir=/usr/share",
		"-Dbashcomp=enabled",
		"-Dzshcomp=/usr/share/zsh/site-functions",
		"-Dmanpage=enabled",
		"-Dpylint=disabled",
		"-Dtests=true",
	})
	meson.compile("build")
end

function package()
	meson.install("build")
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's integration tests (Arch Linux's check()), then the staged
	-- files.
	meson.test("build")
	sh.run([[
		test -x "$ROOT/usr/lib/power-profiles-daemon"
		test -x "$ROOT/usr/bin/powerprofilesctl"
		test -f "$ROOT/usr/lib/systemd/system/power-profiles-daemon.service"
		test -f "$ROOT/usr/share/dbus-1/system.d/org.freedesktop.UPower.PowerProfiles.conf"
		test -f "$ROOT/usr/share/polkit-1/actions/power-profiles-daemon.policy"
		grep -q powerprofilesctl "$ROOT/usr/share/bash-completion/completions/powerprofilesctl"
		test -s "$ROOT/usr/share/zsh/site-functions/_powerprofilesctl"
		grep -q '^\.TH' "$ROOT/usr/share/man/man1/powerprofilesctl.1"
		"$ROOT/usr/lib/power-profiles-daemon" --help-debug | grep 'verbose'
	]])
	return true
end
