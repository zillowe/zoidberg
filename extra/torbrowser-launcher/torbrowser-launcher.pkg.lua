local version = ZOI.VERSION or "0.3.9"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag; the hash was checked against Arch
-- Linux's. Upstream signs neither.
local sha512 =
	"74545c8492bb96d7db695b38888335e9ecf79db2d0cd09530ce4c9c3c414420f0189ed70433afd09668ad52dd190923da5453bc7b493a520020a50f64969f5a7"

-- Tor Browser Launcher, which downloads Tor Browser from the Tor Project,
-- checks its signature, installs it in the home directory and starts it, as
-- Arch Linux builds it. Tor Browser brings its own tor and updates itself. A
-- system tor, which is not packaged, is only needed to download over Tor.

metadata({
	name = "torbrowser-launcher",
	repo = "extra",
	version = version,
	revision = "1",
	description = "Downloads, verifies, installs and starts Tor Browser",
	-- The address in its MetaInfo, on Tor's GitLab, refuses most programs.
	screenshots = {
		{ url = "https://raw.githubusercontent.com/torproject/torbrowser-launcher/49876d899ab7d01224eea3355546778665e37342/screenshot.png", caption = "The settings" },
	},
	website = "https://gitlab.torproject.org/tpo/applications/torbrowser-launcher/",
	git = "https://github.com/torproject/torbrowser-launcher",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Micah Lee and the Tor Project",
		website = "https://gitlab.torproject.org/tpo/applications/torbrowser-launcher/",
	},
	bins = { "torbrowser-launcher" },
	backup = {
		"${usrroot}/etc/apparmor.d/local/torbrowser.Browser.firefox",
		"${usrroot}/etc/apparmor.d/local/torbrowser.Tor.tor",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		commands = { "torbrowser-launcher" },
		hints = { dnf = "torbrowser-launcher", pacman = "torbrowser-launcher", apt = "torbrowser-launcher" },
	},
	tags = { "python", "qt", "tor", "browser", "privacy", "security" },
	sources = {
		{
			url = "https://github.com/torproject/torbrowser-launcher/archive/v" .. version .. "/torbrowser-launcher-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gettext",
					"zoi:@core/patch",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/apparmor",
			"zoi:@core/apparmor:profiles",
			"zoi:@core/gnupg",
			"zoi:@core/python/packaging",
			"zoi:@core/python/requests",
			"zoi:@main/kde/pyside6",
			"zoi:@main/python/gpg",
		},
	},
	runtime = {
		required = {
			"zoi:@core/gnupg",
			"zoi:@core/hicolor-icon-theme",
			"zoi:@core/python",
			"zoi:@core/python/packaging",
			"zoi:@core/python/requests",
			"zoi:@main/kde/pyside6",
			"zoi:@main/python/gpg",
			"zoi:@main/python/pysocks",
		},
		optional = {
			"zoi:@core/apparmor: confines Tor Browser with the profiles in /etc/apparmor.d",
		},
	},
})

local src = "torbrowser-launcher-" .. version

function prepare()
	-- As Arch Linux: setup.py does not write to /etc, and a pyproject.toml
	-- names the build backend.
	sh.run(
		[[
		patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/no-etc-data-files.patch"
		test ! -e "$SRC/pyproject.toml"
		cp "$PKGLUADIR/files/pyproject.toml" "$SRC/"
	]],
		{ SRC = src }
	)
end

function build()
	python.build(src)
end

function package()
	python.install(src)
	sh.run(
		[[
		cd "$SRC/apparmor"
		install -Dm644 torbrowser.Browser.firefox torbrowser.Tor.tor -t "$ROOT/etc/apparmor.d"
		install -Dm644 local/* -t "$ROOT/etc/apparmor.d/local"
		install -Dm644 tunables/torbrowser -t "$ROOT/etc/apparmor.d/tunables"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/LICENSE")
	zlicense(src .. "/apparmor/license.txt")
end

function test()
	-- Its --help and version, the Tor Browser developers' key it checks
	-- downloads with, and the AppArmor profiles.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		w="$(mktemp -d "$PWD/tbl-test.XXXXXX")"
		chmod 700 "$w"
		share="$ROOT/usr/share/torbrowser-launcher"
		test "$(cat "$share/version")" = "$VER"
		HOME="$w" PYTHONPATH="$site" QT_QPA_PLATFORM=offscreen python3 -P -c 'import torbrowser_launcher.launcher, torbrowser_launcher.settings'
		gpg --homedir "$w" --show-keys --with-colons "$share/tor-browser-developers.asc" | grep -q ':EF6E286DDA85EA2A4BA7DE684E2C6E8793298290:'
		test -f "$ROOT/usr/share/locale/de/LC_MESSAGES/torbrowser-launcher.mo"
		test -f "$ROOT/usr/share/applications/org.torproject.torbrowser-launcher.desktop"
		for p in torbrowser.Browser.firefox torbrowser.Tor.tor; do
			apparmor_parser -QTK --base "$ROOT/etc/apparmor.d" -I /etc/apparmor.d "$ROOT/etc/apparmor.d/$p"
		done
		rm -rf "$w"
	]=],
		{ VER = version }
	)
	return true
end
