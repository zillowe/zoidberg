local version = ZOI.VERSION or "0.2.2"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag, as Debian took it (its orig
-- tarball); the hash is the sha256 in Debian's
-- python-proton-keyring-linux_0.2.2-1 .dsc, and the tarball comes from
-- Debian's archive. Upstream signs nothing. Arch Linux has 0.2.3, but only
-- with a hash of its git checkout.
local sha256 = "cb5ae5ea394cb6e6ccbea0d1b3cf96d1cfdb494bff47011e010bda06bce26b9e"

-- Proton's keyring plugins for Linux (@main/python/proton-core's loader):
-- the Proton VPN app keeps its session in the desktop's password store
-- through keyring's Secret Service backend, or through libsecret. Unlike
-- Arch Linux's package, which requires gnome-keyring, any Secret Service
-- provider will do, so none is required: GNOME Keyring or KWallet's
-- Secret Service (kwalletd6) are optional, and KDE Plasma does not pull
-- in GNOME. Upstream's tests mock the keyring; test() checks the staged
-- plugins against a store that is not running.

metadata({
	name = "proton-keyring-linux",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Proton keyring plugins for Linux",
	website = "https://github.com/ProtonVPN/python-proton-keyring-linux",
	git = "https://github.com/ProtonVPN/python-proton-keyring-linux",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Proton AG",
		website = "https://proton.me/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		hints = {
			dnf = "python3-proton-keyring-linux",
			pacman = "python-proton-keyring-linux",
			apt = "python3-proton-keyring-linux",
		},
	},
	tags = { "python", "library", "proton", "keyring", "secrets" },
	sources = {
		{
			url = {
				"https://deb.debian.org/debian/pool/main/p/python-proton-keyring-linux/python-proton-keyring-linux_"
					.. version
					.. ".orig.tar.gz",
				"https://github.com/ProtonVPN/python-proton-keyring-linux/archive/v"
					.. version
					.. "/python-proton-keyring-linux-"
					.. version
					.. ".tar.gz",
			},
			name = "python-proton-keyring-linux-" .. version .. ".tar.gz",
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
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
			"zoi:@main/python/keyring",
			"zoi:@main/python/proton-core",
			"zoi:@core/dbus",
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@main/python/keyring",
			"zoi:@main/python/proton-core",
		},
		optional = {
			"zoi:@core/libsecret:libsecret backend (its typelib, with PyGObject)",
			"zoi:@main/gnome/gnome-keyring:Secret Service provider (GNOME Keyring)",
			"zoi:@main/kde/kwallet:Secret Service provider (KWallet)",
			"zoi:@main/python/pygobject:libsecret backend",
		},
	},
})

local src = "python-proton-keyring-linux-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The staged plugins: registered with proton-core's loader, and on a
	-- private session bus without a Secret Service, the Secret Service
	-- backend reports itself unusable instead of failing.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" dbus-run-session -- python3 -P - "$VER" <<'PY'
import sys
from importlib.metadata import version, entry_points
assert version('proton-keyring-linux') == sys.argv[1], version('proton-keyring-linux')
names = {e.name for e in entry_points(group='proton_loader_keyring')}
assert {'secret_service', 'json'} <= names, names
from proton.keyring_linux.secretservice import KeyringBackendLinuxSecretService
assert KeyringBackendLinuxSecretService._get_priority() == 5.0
assert KeyringBackendLinuxSecretService._validate() is False
PY
	]=],
		{ VER = version }
	)
	return true
end
