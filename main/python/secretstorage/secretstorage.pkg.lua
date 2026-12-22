local version = ZOI.VERSION or "3.5.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- The PyPI sdist; the hash is PyPI's published sha256 (its JSON API).
-- PyPI sdists are not PGP-signed.
local sha256 = "f04b8e4689cbce351744d5537bf6b1329c6fc68f91fa666f60a380edddcd11be"

-- SecretStorage, Python bindings to the freedesktop.org Secret Service
-- (over Jeepney's D-Bus), as Arch Linux's python-secretstorage. keyring
-- (@main/python/keyring) stores secrets through it in whichever Secret
-- Service provider runs: GNOME Keyring or KWallet's (kwalletd6), or
-- KeePassXC. Upstream's tests need a running Secret Service, so test()
-- checks the API against the staged package and that a missing service is
-- reported as such.

metadata({
	name = "secretstorage",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Python bindings to FreeDesktop.org Secret Service API",
	website = "https://github.com/mitya57/secretstorage",
	git = "https://github.com/mitya57/secretstorage",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Dmitry Shachnev",
		website = "https://github.com/mitya57/secretstorage",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		hints = { dnf = "python3-secretstorage", pacman = "python-secretstorage", apt = "python3-secretstorage" },
	},
	tags = { "python", "library", "dbus", "secrets", "keyring" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/s/secretstorage/secretstorage-" .. version .. ".tar.gz",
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
			"zoi:@core/python/cryptography",
			"zoi:@main/python/jeepney",
			"zoi:@core/dbus",
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/python/cryptography",
			"zoi:@main/python/jeepney",
		},
		optional = {
			"zoi:@main/gnome/gnome-keyring:Secret Service provider (GNOME Keyring)",
			"zoi:@main/kde/kwallet:Secret Service provider (KWallet)",
		},
	},
})

local src = "secretstorage-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The staged package: its version, and on a private session bus with
	-- no Secret Service running, the error upstream documents for it.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" dbus-run-session -- python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('SecretStorage') == sys.argv[1], version('SecretStorage')
import secretstorage
from secretstorage.exceptions import SecretServiceNotAvailableException
conn = secretstorage.dbus_init()
assert not secretstorage.check_service_availability(conn)
try:
    secretstorage.get_default_collection(conn)
except SecretServiceNotAvailableException:
    pass
else:
    raise AssertionError('no Secret Service should be running')
PY
	]=],
		{ VER = version }
	)
	return true
end
