local version = ZOI.VERSION or "51.1"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file (sha512),
-- and its sha256 GNOME's own checksum file. GNOME publishes no signature
-- for the tarball (Arch Linux builds the signed git tag, which needs a
-- checkout).
local sha512 =
	"12db515e2485e15055567aaa8365ad13480a59f7335097ca104a369ef0e1257abbe9a3762caee6aa108b2070283d1fa7494abc3fde5bd2db283523fbe2f7d4c1"
local major = version:match("^(%d+)")

-- GNOME's keyring daemon: the freedesktop.org Secret Service
-- (org.freedesktop.secrets) for passwords and keys, its PKCS#11 module and
-- the PAM module that unlocks it at login, built as Arch Linux's
-- gnome-keyring: libcap-ng, systemd user units and the manual pages; SELinux
-- as Fedora. Arch's patch (patches/) adds Cinnamon to the autostart
-- files. As Arch Linux's install script (systemctl --global enable), the
-- daemon's socket is enabled for every user in the vendor
-- sockets.target.wants. The SSH agent is GCR 4's (@main/gnome/gcr-4).
-- Upstream's tests run in test() on a private session bus; as in Arch
-- Linux, their result is not fatal (the secure memory tests fail without
-- an unlimited locked-memory limit).

metadata({
	name = "gnome-keyring",
	repo = "main/gnome",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Stores passwords and encryption keys",
	website = "https://gitlab.gnome.org/GNOME/gnome-keyring",
	git = "https://gitlab.gnome.org/GNOME/gnome-keyring",
	license = "GPL-2.0-or-later AND LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Stef Walter, Niels De Graef and the GNOME Keyring contributors",
		website = "https://gitlab.gnome.org/GNOME/gnome-keyring",
	},
	bins = { "gnome-keyring", "gnome-keyring-3", "gnome-keyring-daemon" },
	provides = { "org.freedesktop.secrets" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		commands = { "gnome-keyring-daemon" },
		hints = { dnf = "gnome-keyring", pacman = "gnome-keyring", apt = "gnome-keyring" },
	},
	tags = { "c", "daemon", "secrets", "keyring", "pam", "gnome" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/gnome-keyring/" .. major .. "/gnome-keyring-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/gnome-keyring/"
					.. major
					.. "/gnome-keyring-"
					.. version
					.. ".tar.xz",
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
					-- The manual pages.
					"zoi:@core/docbook/xsl",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/libcap-ng",
					"zoi:@core/libgcrypt",
					"zoi:@core/libselinux",
					"zoi:@core/libxslt",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/p11-kit",
					"zoi:@core/pam",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/systemd",
					"zoi:@core/systemd:libs",
					"zoi:@main/gnome/gcr:dev",
					"zoi:@main/gnome/gcr-4:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/libcap-ng",
			"zoi:@core/libgcrypt",
			"zoi:@core/libselinux",
			"zoi:@core/pam",
			"zoi:@core/systemd:libs",
			"zoi:@main/dconf",
			"zoi:@main/gnome/gcr",
			"zoi:@main/gnome/gcr-4",
		},
	},
	test = {
		required = {
			"zoi:@core/dbus",
		},
	},
})

local src = "gnome-keyring-" .. version

function prepare()
	once.run("prepared", function()
		sh.run(
			[[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/0001-daemon-Add-Cinnamon-to-autostart-files.patch"]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Dselinux=enabled" })
		meson.compile("build")
	end)
end

function package()
	sh.run([[meson install -C build --no-rebuild --destdir "$ROOT"]])
	-- As Arch Linux's install script: the socket starts with every user's
	-- session.
	sh.run([[
		wants="$ROOT/usr/lib/systemd/user/sockets.target.wants"
		install -dm755 "$wants"
		ln -s ../gnome-keyring-daemon.socket "$wants/gnome-keyring-daemon.socket"
	]])
	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.LIB")
end

function test()
	-- Upstream's tests, as Arch Linux runs them (not fatal), then the
	-- staged daemon, its modules, units and autostart files.
	sh.run([[
		dbus-run-session -- meson test -C build --print-errorlogs || echo "gnome-keyring: some upstream tests failed (not fatal, as in Arch Linux)"
		"$ROOT/usr/bin/gnome-keyring-daemon" --version | grep -q "$VER"
		test -e "$ROOT/usr/lib/security/pam_gnome_keyring.so"
		test -e "$ROOT/usr/lib/pkcs11/gnome-keyring-pkcs11.so"
		test -f "$ROOT/usr/lib/systemd/user/gnome-keyring-daemon.socket"
		test -L "$ROOT/usr/lib/systemd/user/sockets.target.wants/gnome-keyring-daemon.socket"
		grep -q 'Cinnamon' "$ROOT/etc/xdg/autostart/gnome-keyring-secrets.desktop"
		ls "$ROOT"/usr/share/man/man1/gnome-keyring-daemon.1* >/dev/null
	]], { VER = version })
	return true
end
