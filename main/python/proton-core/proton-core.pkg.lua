local version = ZOI.VERSION or "0.7.4"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- GitHub's archive of the release's tag, pinned by hash. Upstream signs
-- nothing.
local sha256 = "602f2554333a9165e56ab9fc4c42960dc6ebaf4eb8a64cbb2e1d95d72dcf20c2"

-- Proton's core Python library (the Proton API session with SRP
-- authentication, the transports with alternative routing, and the
-- loader for keyring and view plugins), used by the Proton VPN app
-- (@main/proton-vpn-gtk-app), as Arch Linux's python-proton-core.
-- Upstream's tests need pyotp and network access to Proton's API, so
-- test() checks the staged library offline: its plugins load, and the SRP
-- password hashing computes.

metadata({
	name = "proton-core",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Core logic used by the other Proton components",
	website = "https://github.com/ProtonVPN/python-proton-core",
	git = "https://github.com/ProtonVPN/python-proton-core",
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
		hints = { dnf = "python3-proton-core", pacman = "python-proton-core", apt = "python3-proton-core" },
	},
	tags = { "python", "library", "proton", "vpn" },
	sources = {
		{
			url = "https://github.com/ProtonVPN/python-proton-core/archive/v"
				.. version
				.. "/python-proton-core-"
				.. version
				.. ".tar.gz",
			name = "python-proton-core-" .. version .. ".tar.gz",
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
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/python/bcrypt",
			"zoi:@core/python/requests",
			"zoi:@main/python/aiohttp",
			"zoi:@main/python/pyopenssl",
			"zoi:@main/python/python-gnupg",
		},
	},
	-- What the package imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@core/python/bcrypt",
			"zoi:@core/python/requests",
			"zoi:@main/python/aiohttp",
			"zoi:@main/python/pyopenssl",
			"zoi:@main/python/python-gnupg",
		},
	},
})

local src = "python-proton-core-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The staged library: its version, the plugins it registers through
	-- entry points, an SRP password hash (bcrypt, with a password longer
	-- than bcrypt's 72 bytes) and the JSON-file keyring in a temporary home.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		export HOME="$(mktemp -d)" XDG_CONFIG_HOME="" XDG_CACHE_HOME="" XDG_DATA_HOME=""
		PYTHONPATH="$site" python3 -P - "$VER" <<'PY'
import hashlib, sys
from importlib.metadata import version
assert version('proton-core') == sys.argv[1], version('proton-core')
from proton.loader import Loader
assert Loader.get('transport', 'aiohttp').__name__ == 'AiohttpTransport'
assert Loader.get('transport', 'alternativerouting').__name__ == 'AlternativeRoutingTransport'
assert Loader.get('keyring', 'json').__name__ == 'KeyringBackendJsonFiles'
from proton.session.srp.util import hash_password, PM_VERSION
h = hash_password(hashlib.sha512, b'z' * 100, b'0123456789', b'\x01' * 256, PM_VERSION)
assert len(h) == 64, len(h)
from proton.keyring.textfile import KeyringBackendJsonFiles
k = KeyringBackendJsonFiles()
k['zoi-test'] = {'a': 1}
assert k['zoi-test'] == {'a': 1}
del k['zoi-test']
from proton.session import Session
Session()
PY
	]=],
		{ VER = version }
	)
	return true
end
