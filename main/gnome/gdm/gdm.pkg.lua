local version = ZOI.VERSION or "51.2"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file
-- (sha512). GNOME publishes no signature for it (Arch Linux builds the git
-- tag, unsigned).
local sha512 = "80a0297c75efb927e8646ed0f0c2fc5cdc6401dca1c8f14705513ce88f1e3ba2355ab8e782e60dd7aa27d394508977c9394f0ae1ece288267601b74657e8115a"
local major = version:match("^(%d+)")

-- The GNOME Display Manager, as Arch Linux builds it, but Wayland only: the
-- login screen runs GNOME Shell in a Wayland session as a dynamic greeter
-- user (systemd's userdb, homes under /run/gdm/home), and only Wayland
-- sessions are offered (-Dx11-support=false, so no X server, Xsession
-- script or XDMCP; Arch's Xsession patch has nothing to patch then).
-- Built: the daemon with its systemd unit, PAM services for Arch Linux's
-- PAM layout (pambase's system-login stacks, -Ddefault-pam-config=arch:
-- password, autologin, fingerprint (fprintd, optional), smartcard and the
-- launch environment), the pam_gdm module (unlocking the keyring with the
-- login password), AccountsService for the user list, Plymouth handover
-- (a flicker-free boot: GDM takes over from the splash screen), audit
-- logging (libaudit), kernel keyring support (keyutils), the gdmflexiserver
-- and gdm-config tools, libgdm with its introspection data, the polkit
-- rules, the translations and SELinux (as Fedora). As Arch, smartcard login is off by default (a schema
-- override) and the gdm group comes from usr/lib/sysusers.d (systemd's
-- hooks). Upstream's tests (check) run in test().
-- Split as Arch Linux's pkgbase (Arch's package names in brackets):
--   main:   the display manager, its units, PAM services and data [gdm]
--   libgdm: the greeter library, its typelib and the login screen schema
--           [libgdm]
--   dev:    headers, .so link, pkg-config file and GIR (Arch keeps them in
--           libgdm)

metadata({
	name = "gdm",
	repo = "main/gnome",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "Display manager and login screen",
	website = "https://gitlab.gnome.org/GNOME/gdm",
	git = "https://gitlab.gnome.org/GNOME/gdm",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The GNOME Project",
		website = "https://gitlab.gnome.org/GNOME/gdm",
	},
	sub_packages = { "main", "libgdm", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "gdm", "gdmflexiserver" },
		libgdm = {},
		dev = {},
	},
	sub_provides = {
		main = {},
		libgdm = { "libgdm.so" },
		dev = {},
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
			commands = { "gdm" },
			hints = { dnf = "gdm", pacman = "gdm", apt = "gdm3" },
		},
		libgdm = {
			libs = { "libgdm.so.1" },
			hints = { dnf = "gdm", pacman = "libgdm", apt = "libgdm1" },
		},
	},
	tags = { "c", "display-manager", "login", "gnome", "wayland", "pam" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/gdm/" .. major .. "/gdm-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/gdm/" .. major .. "/gdm-" .. version .. ".tar.xz",
			},
			sha512 = sha512,
		},
		{ path = "patches/0001-manager-quit-plymouth-with-transition.patch" },
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/audit:dev",
					"zoi:@core/docbook/xsl",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/json-glib:dev",
					"zoi:@core/keyutils",
					"zoi:@core/libcanberra",
					"zoi:@core/libgudev",
					"zoi:@core/libselinux",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pam",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/polkit",
					"zoi:@core/systemd",
					"zoi:@main/accountsservice:dev",
					"zoi:@main/dconf:dev",
					"zoi:@main/gdk-pixbuf2:dev",
					"zoi:@main/plymouth:dev",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/check",
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/audit:libs",
					"zoi:@core/bash",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/json-glib",
					"zoi:@core/keyutils",
					"zoi:@core/libcanberra",
					"zoi:@core/libgudev",
					"zoi:@core/libselinux",
					"zoi:@core/pam",
					"zoi:@core/pambase",
					"zoi:@core/polkit",
					"zoi:@core/systemd",
					"zoi:@core/systemd:libs",
					"zoi:@main/accountsservice",
					"zoi:@main/gdk-pixbuf2",
					"zoi:@main/gnome/gdm:libgdm",
					"zoi:@main/gnome/gnome-session",
					"zoi:@main/gnome/gnome-shell",
					"zoi:@main/upower",
				},
				optional = {
					-- Fingerprint login.
					"zoi:@main/fprintd",
					-- The boot splash GDM takes over from.
					"zoi:@main/plymouth",
				},
			},
			libgdm = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/systemd:libs",
					"zoi:@main/dconf",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/gnome/gdm:libgdm",
				},
			},
		},
	},
})

-- A restart would end the sessions of everybody logged in.
service({
	units = {
		systemd = { "gdm.service" },
	},
	restart = false,
})

local src = "gdm-" .. version
local libgdm_files = {
	"usr/lib/libgdm.so.*",
	"usr/lib/girepository-1.0",
	"usr/share/glib-2.0/schemas/org.gnome.login-screen.gschema.xml",
}
local dev_files = {
	"usr/include",
	"usr/lib/libgdm.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
}

-- Upstream's merge request 439: when GNOME Shell needs more than 10 s to start
-- after an automatic login, GDM's timer quit Plymouth in a way that switched
-- to tty1, and a login screen covered the session. Drop it with a release
-- that has it.
function prepare()
	once.run("prepared", function()
		sh.run([[patch -d "$SRC" -Np1 -i ../0001-manager-quit-plymouth-with-transition.patch]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Ddbus-sys=/usr/share/dbus-1/system.d",
			"-Ddefault-pam-config=arch",
			"-Ddefault-path=/usr/local/bin:/usr/local/sbin:/usr/bin",
			"-Drun-dir=/run/gdm",
			"-Dx11-support=false",
			"-Dgdm-xsession=false",
			"-Dselinux=enabled",
			"-Dlibaudit=enabled",
			"-Dplymouth=enabled",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.remove(libgdm_files)
		files.remove(dev_files)
		-- As Arch Linux: the gdm group, the state directory and smartcard
		-- login off by default.
		sh.run([[
			install -Dm644 /dev/stdin "$ROOT/usr/lib/sysusers.d/gdm.conf" <<'EOF'
g gdm - -
EOF
			install -Dm644 /dev/stdin "$ROOT/usr/lib/tmpfiles.d/gdm-state.conf" <<'EOF'
d /var/lib/gdm 0711 root root -
EOF
			install -Dm644 /dev/stdin "$ROOT/usr/share/glib-2.0/schemas/30_org.zoios.gdm.gschema.override" <<'EOF'
[org.gnome.login-screen]
enable-smartcard-authentication=false
EOF
		]])
	elseif sub == "libgdm" then
		files.keep(libgdm_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (check), as Arch Linux runs them, then the
		-- staged daemon, its PAM services and units, without X11 parts.
		main = [[
			meson test -C build --print-errorlogs
			test -x "$ROOT/usr/bin/gdm"
			for p in gdm-password gdm-autologin gdm-launch-environment \
				gdm-fingerprint gdm-smartcard; do
				test -f "$ROOT/usr/lib/pam.d/$p"
			done
			grep -q 'system-local-login' "$ROOT/usr/lib/pam.d/gdm-password"
			test -e "$ROOT/usr/lib/security/pam_gdm.so"
			test -f "$ROOT/usr/lib/systemd/system/gdm.service"
			test -x "$ROOT/usr/lib/gdm-wayland-session"
			if test -e "$ROOT/usr/lib/gdm-x-session" || test -e "$ROOT/etc/gdm/Xsession"; then
				exit 1
			fi
			# gdm runs Plymouth's program, it does not link the library.
			grep -q 'plymouth quit' "$ROOT/usr/bin/gdm"
			test -f "$ROOT/usr/lib/sysusers.d/gdm.conf"
		]],
		libgdm = [[
			test -e "$ROOT/usr/lib/libgdm.so.1"
			test -s "$ROOT/usr/lib/girepository-1.0/Gdm-1.0.typelib"
			test -f "$ROOT/usr/share/glib-2.0/schemas/org.gnome.login-screen.gschema.xml"
		]],
		dev = [[
			test -f "$ROOT/usr/include/gdm/gdm-client.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion gdm)" = "$VER"
		]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
