local version = ZOI.VERSION or "25.1.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 =
	"746f4469cd9be79f4639f814bee99ddca71200a7bfb31c8f34ca88cc760ee73665fc0d4e46d50ca003911fcfab0dd153fd555ec6cb9127066c1e1e0fd63755b5"
-- PyPI sdists are not PGP-signed. The hash matches Alpine Linux's APKBUILD
-- (sha512). Arch Linux builds the same tag from git (upstream signs tags
-- with SSH, not PGP).

-- As Arch Linux's python-argon2-cffi (passlib's Argon2 backend): a wheel
-- built with hatchling and installed with installer, and upstream's tests
-- with Hypothesis.

metadata({
	name = "argon2-cffi",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Argon2 for Python",
	website = "https://argon2-cffi.readthedocs.io/",
	git = "https://github.com/hynek/argon2-cffi",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Hynek Schlawack",
		website = "https://hynek.me/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-argon2-cffi", pacman = "python-argon2-cffi", apt = "python3-argon2" },
	},
	tags = { "python", "library", "crypto", "password" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/a/argon2-cffi/argon2_cffi-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gzip",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/hatch-fancy-pypi-readme",
					"zoi:@core/python/hatch-vcs",
					"zoi:@core/python/hatchling",
					"zoi:@core/python/installer",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/python/argon2-cffi-bindings",
		},
	},
	test = {
		required = {
			"zoi:@core/python/argon2-cffi-bindings",
			"zoi:@core/python/hypothesis",
			"zoi:@core/python/pytest",
		},
	},
})

local src = "argon2_cffi-" .. version

function build()
	sh.run(
		[[
		export SETUPTOOLS_SCM_PRETEND_VERSION="$VER"
		cd "$SRC" && python -m build --wheel --no-isolation
	]],
		{ SRC = src, VER = version }
	)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

local check = [==[
from importlib.metadata import version
from argon2 import PasswordHasher
ph = PasswordHasher()
h = ph.hash('secret')
assert h.startswith('$argon2id$') and ph.verify(h, 'secret')
assert version('argon2-cffi') == VER, version('argon2-cffi')]==]

function test()
	-- Upstream's tests against the staged package (its sources are under
	-- src/); then a password hashes and verifies.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		export PYTHONPATH="$site${PYTHONPATH:+:$PYTHONPATH}"
		cd "$SRC"
		PYTHONDONTWRITEBYTECODE=1 python3 -P -m pytest -p no:cacheprovider tests
		python3 -c "VER = '$VER'
$CHECK"
	]=],
		{ SRC = src, VER = version, CHECK = check }
	)
	return true
end
