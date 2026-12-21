local version = ZOI.VERSION or "0.20"
local meson = REQUIRE("meson")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Alpine Linux's APKBUILD and
-- Fedora's sources file (sha512). Arch Linux builds the git tag (unsigned).
local sha512 =
	"4793fa246bc846cf5c28c0715c112cfd077dd2036ae3e27163949b711dcb6f65582a29c1e8993472538f92825cbff1c8537015ddaac8798aa6f2d6de64dcb47d"

-- xdg-user-dirs-update and xdg-user-dir, as Arch Linux builds them (with the
-- manual pages, the translations, the autostart entry and the systemd user
-- unit). xdg-user-dirs.service is enabled for every user in the vendor
-- graphical-session-pre.target.wants, as Arch Linux's install script does
-- with systemctl --global enable.

metadata({
	name = "xdg-user-dirs",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Manage user directories like ~/Desktop and ~/Music",
	website = "https://www.freedesktop.org/wiki/Software/xdg-user-dirs",
	git = "https://gitlab.freedesktop.org/xdg/xdg-user-dirs",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Alexander Larsson and the xdg-user-dirs contributors",
		website = "https://gitlab.freedesktop.org/xdg/xdg-user-dirs",
	},
	bins = { "xdg-user-dir", "xdg-user-dirs-update" },
	backup = {
		"${usrroot}/etc/xdg/user-dirs.conf",
		"${usrroot}/etc/xdg/user-dirs.defaults",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "xdg-user-dir", "xdg-user-dirs-update" },
		hints = { dnf = "xdg-user-dirs", pacman = "xdg-user-dirs", apt = "xdg-user-dirs" },
	},
	tags = { "c", "cli", "desktop", "freedesktop" },
	sources = {
		{
			url = "https://user-dirs.freedesktop.org/releases/xdg-user-dirs-" .. version .. ".tar.xz",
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
					"zoi:@core/docbook-xsl",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/libxslt",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					-- systemd's user unit directory.
					"zoi:@core/systemd",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
	},
})

local src = "xdg-user-dirs-" .. version

function build()
	meson.setup(src, "build", { "-Ddocs=true", "-Dnls=true" })
	meson.compile("build")
end

function package()
	meson.install("build")
	sh.run([[
		wants="$ROOT/usr/lib/systemd/user/graphical-session-pre.target.wants"
		install -dm755 "$wants"
		ln -s ../xdg-user-dirs.service "$wants/xdg-user-dirs.service"
	]])
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests (Arch Linux's check()), then xdg-user-dirs-update
	-- creates the default directories in a scratch home, which
	-- xdg-user-dir reports.
	meson.test("build")
	sh.run([[
		test -f "$ROOT/usr/lib/systemd/user/xdg-user-dirs.service"
		test -L "$ROOT/usr/lib/systemd/user/graphical-session-pre.target.wants/xdg-user-dirs.service"
		test -f "$ROOT/etc/xdg/user-dirs.defaults"
		ls "$ROOT"/usr/share/man/man1/xdg-user-dirs-update.1* >/dev/null
		export HOME="$PWD/xdg-home" XDG_CONFIG_HOME="$PWD/xdg-home/.config" XDG_CONFIG_DIRS="$ROOT/etc/xdg" LC_ALL=C
		mkdir -p "$HOME"
		"$ROOT/usr/bin/xdg-user-dirs-update"
		grep -q '^XDG_MUSIC_DIR=' "$XDG_CONFIG_HOME/user-dirs.dirs"
		test "$("$ROOT/usr/bin/xdg-user-dir" MUSIC)" = "$HOME/Music"
		test -d "$HOME/Music"
	]])
	return true
end
