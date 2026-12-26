local version = ZOI.VERSION or "0.5.7"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- The PyPI sdist; the hash is PyPI's published sha256 (its JSON API).
-- Upstream signs its GitHub release assets, not the PyPI sdist.
local sha256 = "73ea46219f992b361eb1ce54cb0968101670654454916a3ee5df8bb9bf0cc8cc"

-- python-gnupg, a wrapper around the gpg program, as Arch Linux's
-- python-gnupg. Proton's core library (@main/python/proton-core) verifies
-- the signed server lists and keys with it. Its pyproject pins setuptools
-- below 75 only to keep old Pythons building, so the build skips that
-- version check. Upstream's test suite runs against the staged module with
-- GnuPG in a temporary home (as Arch Linux's check()).

metadata({
	name = "python-gnupg",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "A wrapper for the Gnu Privacy Guard (GPG or GnuPG)",
	website = "https://github.com/vsajip/python-gnupg",
	git = "https://github.com/vsajip/python-gnupg",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Vinay Sajip",
		website = "https://github.com/vsajip/python-gnupg",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		hints = { dnf = "python3-gnupg", pacman = "python-gnupg", apt = "python3-gnupg" },
	},
	tags = { "python", "library", "gnupg", "pgp", "crypto" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/p/python-gnupg/python_gnupg-" .. version .. ".tar.gz",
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
			"zoi:@core/gnupg",
		},
	},
	runtime = {
		required = {
			"zoi:@core/gnupg",
			"zoi:@core/python",
		},
	},
})

local src = "python_gnupg-" .. version

function build()
	python.build(src, { skip_dependency_check = true })
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE.txt")
end

function test()
	-- Upstream's tests, then a key generated, a message signed and
	-- verified through the staged module.
	sh.run(
		[=[
		# It expects that a read-only file cannot be written; root can.
		grep -q 'def test_invalid_outputs(' "$SRC/test_gnupg.py"
		sed -i 's/def test_invalid_outputs(/def skip_invalid_outputs(/' "$SRC/test_gnupg.py"
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		(cd "$SRC" && NO_EXTERNAL_TESTS=1 PYTHONPATH="$site" python3 test_gnupg.py)
		export GNUPGHOME="$(mktemp -d)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import os, sys
from importlib.metadata import version
assert version('python-gnupg') == sys.argv[1], version('python-gnupg')
import gnupg
gpg = gnupg.GPG(gnupghome=os.environ['GNUPGHOME'])
key = gpg.gen_key(gpg.gen_key_input(name_email='zoi@example.org', no_protection=True,
                                    key_type='EDDSA', key_curve='ed25519'))
assert key.fingerprint, key.stderr
signed = gpg.sign('zoi', keyid=key.fingerprint)
assert gpg.verify(signed.data).valid
PY
	]=],
		{ SRC = src, VER = version }
	)
	return true
end
