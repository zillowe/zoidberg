local version = ZOI.VERSION or "128"
local meson = REQUIRE("meson")
local sh = REQUIRE("sh")
-- Upstream publishes no release tarball, so this is GitHub's archive of the
-- 128 tag (Arch Linux builds the same tag from git). Upstream signs nothing;
-- the hash matches Alpine Linux's APKBUILD (and Gentoo's Manifest).
local sha512 =
	"a5c38c7214da42ac6db0a00cec1cb3927d57163f5bd47b4e59700ad83e30ad3ff85563e27375d0603d3cf3351bd5da8634e1354885d01b7c693cda7b68483345"

-- Built as Arch Linux builds it: polkitd with the Duktape JavaScript engine
-- for its rules, logind session tracking (libsystemd), PAM authentication
-- through system-auth, the GObject introspection data, the manual pages, the
-- gtk-doc API reference, the translations and upstream's tests. The PAM file
-- goes to upstream's default /usr/lib/pam.d, which Linux-PAM always reads
-- after /etc/pam.d (PAM_CONFIG_DIST_D in libpam/pam_private.h), as in Arch
-- Linux; a copy in /etc/pam.d overrides it. Differences from Arch:
-- - Arch's three patches are left out: a fixed GID for polkitd (the
--   sysusers file upstream installs allocates one), the socket-activated
--   agent helper (upstream's own polkit-agent-helper@.service and socket
--   are installed instead) and the "arch" OS type, whose effect (PAM
--   including system-auth, the wheel group as administrators) is set here
--   with -Dpam_include and -Dprivileged_group, so the build host's
--   distribution is never autodetected.
-- - No examples (Arch builds them but installs none).
-- The polkitd user comes from usr/lib/sysusers.d/polkit.conf and
-- /etc/polkit-1/rules.d from usr/lib/tmpfiles.d/polkit-tmpfiles.conf (systemd's
-- hooks); pkexec and polkit-agent-helper-1 are setuid root.

metadata({
	name = "polkit",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Toolkit for defining and handling authorizations of unprivileged processes",
	website = "https://github.com/polkit-org/polkit",
	git = "https://github.com/polkit-org/polkit",
	license = "LGPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The polkit developers",
		website = "https://github.com/polkit-org/polkit",
	},
	bins = { "pkaction", "pkcheck", "pkexec", "pkttyagent" },
	provides = { "libpolkit-agent-1.so", "libpolkit-gobject-1.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libpolkit-gobject-1.so.0", "libpolkit-agent-1.so.0" },
		commands = { "pkexec" },
		hints = { dnf = "polkit", pacman = "polkit", apt = "polkitd" },
	},
	tags = { "c", "daemon", "library", "security", "authorization" },
	sources = {
		{
			url = "https://github.com/polkit-org/polkit/archive/refs/tags/" .. version .. ".tar.gz",
			name = "polkit-" .. version .. ".tar.gz",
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
					-- The manual pages (xsltproc and the DocBook stylesheets).
					"zoi:@core/docbook-xml",
					"zoi:@core/docbook-xsl",
					"zoi:@core/duktape",
					"zoi:@core/expat",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/gtk-doc",
					"zoi:@core/libxslt",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pam",
					"zoi:@core/pkgconf",
					-- libsystemd (logind session tracking), and the unit,
					-- sysusers and tmpfiles directories.
					"zoi:@core/systemd",
					-- Upstream's tests: test/wrapper.py starts a private bus
					-- with python-dbusmock (they skip themselves where user
					-- namespaces are not allowed).
					"zoi:@core/python",
					"zoi:@main/python/dbus-python",
					"zoi:@main/python/python-dbusmock",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/duktape",
			"zoi:@core/expat",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/pam",
			-- As Arch Linux: polkitd runs as a systemd service, its user and
			-- directories come from systemd's sysusers and tmpfiles.
			"zoi:@core/systemd",
			"zoi:@core/systemd:libs",
		},
	},
})

local src = "polkit-" .. version

function build()
	meson.setup(src, "build", {
		"-Dsession_tracking=logind",
		"-Dauthfw=pam",
		"-Dpam_include=system-auth",
		"-Dprivileged_group=wheel",
		"-Dpolkitd_user=polkitd",
		"-Dexamples=false",
		"-Dtests=true",
		"-Dintrospection=true",
		"-Dgettext=true",
		"-Dgtk_doc=true",
		"-Dman=true",
	})
	meson.compile("build")
end

function package()
	-- meson's install script only sets the setuid bits and the rules.d
	-- owner when run as root; the bits are set here, the owner comes from
	-- the tmpfiles rule.
	meson.install("build")
	sh.run([[
		chmod 4755 "$ROOT/usr/bin/pkexec" "$ROOT/usr/lib/polkit-1/polkit-agent-helper-1"
		chmod 0750 "$ROOT/etc/polkit-1/rules.d"
	]])
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests (Arch Linux's check()), then the staged programs and
	-- files: pkaction lists the actions in the staged tree, polkitd links
	-- Duktape and libsystemd, the PAM file in /usr/lib/pam.d uses
	-- system-auth, pkexec is setuid and the typelibs are there.
	meson.test("build", { "-t", "3" })
	sh.run(
		[[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		"$ROOT/usr/bin/pkaction" --version | grep -F "$VER"
		readelf -d "$ROOT/usr/lib/polkit-1/polkitd" | grep -q 'libduktape'
		readelf -d "$ROOT/usr/lib/polkit-1/polkitd" | grep -q 'libsystemd'
		test -u "$ROOT/usr/bin/pkexec"
		test -u "$ROOT/usr/lib/polkit-1/polkit-agent-helper-1"
		grep -q 'system-auth' "$ROOT/usr/lib/pam.d/polkit-1"
		test ! -e "$ROOT/etc/pam.d/polkit-1"
		test -s "$ROOT/usr/lib/girepository-1.0/Polkit-1.0.typelib"
		test -s "$ROOT/usr/lib/girepository-1.0/PolkitAgent-1.0.typelib"
		test -s "$ROOT/usr/share/gir-1.0/Polkit-1.0.gir"
		grep -q 'unix-group:wheel' "$ROOT/usr/share/polkit-1/rules.d/50-default.rules"
		test -f "$ROOT/usr/share/polkit-1/actions/org.freedesktop.policykit.policy"
		test -f "$ROOT/usr/lib/sysusers.d/polkit.conf"
		test -f "$ROOT/usr/lib/tmpfiles.d/polkit-tmpfiles.conf"
		test -f "$ROOT/usr/lib/systemd/system/polkit.service"
		ls "$ROOT"/usr/share/man/man8/polkit.8* >/dev/null
		pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" \
			polkit-gobject-1 polkit-agent-1
	]],
		{ VER = version }
	)
	return true
end
