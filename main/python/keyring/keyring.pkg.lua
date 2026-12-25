local version = ZOI.VERSION or "25.7.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- The PyPI sdist; the hash is PyPI's published sha256 (its JSON API).
-- PyPI sdists are not PGP-signed. patches/ drops coherent.licensed from
-- the build requirements, as Arch Linux does (it only writes license
-- metadata and is not packaged).
local sha256 = "fe01bd85eb3f8fb3dd0405defdeac9a5b4f6f0439edbb3149577f244a2e8245b"

-- keyring, Python's access to the system's password store, as Arch
-- Linux's python-keyring: on Linux its backends are the freedesktop.org
-- Secret Service (through SecretStorage), libsecret (through PyGObject,
-- when installed) and KWallet's D-Bus API (through dbus-python, when
-- installed). Whichever store runs is used: GNOME Keyring or KWallet
-- (both only optional here, so neither desktop is pulled in). The Proton
-- VPN app keeps its session in it (@main/python/proton-keyring-linux).

metadata({
	name = "keyring",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Store and access your passwords safely",
	website = "https://github.com/jaraco/keyring",
	git = "https://github.com/jaraco/keyring",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Kang Zhang, Jason R. Coombs and the keyring contributors",
		website = "https://github.com/jaraco/keyring",
	},
	bins = { "keyring" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		hints = { dnf = "python3-keyring", pacman = "python-keyring", apt = "python3-keyring" },
	},
	tags = { "python", "library", "keyring", "secrets", "cli" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/k/keyring/keyring-" .. version .. ".tar.gz",
			sha256 = sha256,
		},
		{ path = "patches/0001-drop-coherent-licensed.patch" },
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/patch",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/setuptools-scm",
					"zoi:@core/python/wheel",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/python/jaraco.context",
			"zoi:@core/python/jaraco.functools",
			"zoi:@main/python/jaraco.classes",
			"zoi:@main/python/jeepney",
			"zoi:@main/python/secretstorage",
			"zoi:@core/dbus",
			"zoi:@core/python/pyfakefs",
			"zoi:@core/python/pytest",
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/python/jaraco.context",
			"zoi:@core/python/jaraco.functools",
			"zoi:@main/python/jaraco.classes",
			"zoi:@main/python/jeepney",
			"zoi:@main/python/secretstorage",
		},
		optional = {
			"zoi:@main/python/dbus-python:KWallet backend",
			"zoi:@main/python/pygobject:libsecret backend",
			"zoi:@main/gnome/gnome-keyring:Secret Service provider (GNOME Keyring)",
			"zoi:@main/kde/kwallet:Secret Service provider (KWallet)",
		},
	},
})

local src = "keyring-" .. version

function prepare()
	sh.run(
		[[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/0001-drop-coherent-licensed.patch"]],
		{ SRC = src }
	)
end

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests against the staged package (on a private session
	-- bus; the backends whose service is not running skip themselves),
	-- then the CLI with an in-memory backend from a configuration file.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		(cd "$SRC" && PYTHONPATH="$site" dbus-run-session -- \
			python3 -m pytest -q -p no:cacheprovider tests)
		mkdir -p cfg/python_keyring
		cat > cfg/python_keyring/keyringrc.cfg <<'EOF'
[backend]
default-keyring=keyring.backends.null.Keyring
EOF
		export XDG_CONFIG_HOME="$PWD/cfg"
		PYTHONPATH="$site" "$ROOT/usr/bin/keyring" --list-backends | grep -qF 'keyring.backends.fail.Keyring'
		PYTHONPATH="$site" "$ROOT/usr/bin/keyring" diagnose | grep -qxF "config path: $PWD/cfg/python_keyring/keyringrc.cfg"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('keyring') == sys.argv[1], version('keyring')
import keyring
from keyring.backends import SecretService, null
assert isinstance(keyring.get_keyring(), null.Keyring)
assert keyring.get_password('zoi', 'user') is None
# Without a running service the backend is unusable, but not for want of
# SecretStorage.
try:
    SecretService.Keyring.priority
except RuntimeError as e:
    assert not str(e).startswith('SecretStorage'), e
PY
	]=],
		{ SRC = src, VER = version }
	)
	return true
end
