local version = ZOI.VERSION or "5.7.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 =
	"1abb448332e1a790acacc5e71fff2fcc1203ec52504ce03d103980f134b73cca41de1675873741bab6725bd8510867dff15b473dce3966bb9f3504780235dc40"
-- PyPI sdists are not PGP-signed. The hash matches Alpine Linux's APKBUILD
-- (sha512); Arch Linux is at a newer release, built from git.

-- As Arch Linux's python-stevedore (plugin loading; dogpile.cache uses it):
-- a wheel built with setuptools and pbr (told the version, as the sdist has
-- no git metadata) and installed with installer, and upstream's tests (as
-- Alpine Linux runs them) without the Sphinx extension's.

metadata({
	name = "stevedore",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Manage dynamic plugins for Python applications",
	website = "https://docs.openstack.org/stevedore/",
	git = "https://opendev.org/openstack/stevedore",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "OpenStack",
		website = "https://www.openstack.org/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-stevedore", pacman = "python-stevedore", apt = "python3-stevedore" },
	},
	tags = { "python", "library", "plugins" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/s/stevedore/stevedore-" .. version .. ".tar.gz",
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
					"zoi:@core/python/installer",
					"zoi:@core/python/pbr",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
		},
	},
	test = {
		required = {
			"zoi:@core/python/pytest",
		},
	},
})

local src = "stevedore-" .. version

function build()
	sh.run(
		[[
		export PBR_VERSION="$VER"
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
from stevedore import ExtensionManager
names = ExtensionManager('console_scripts').names()
assert version('stevedore') == VER, version('stevedore')]==]

function test()
	-- Upstream's tests, imported from the staged package (the Sphinx
	-- extension's left out), without writing bytecode into it; then plugins
	-- are listed.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		export PYTHONPATH="$site${PYTHONPATH:+:$PYTHONPATH}"
		cd "$SRC"
		PYTHONDONTWRITEBYTECODE=1 python3 -P -m pytest -p no:cacheprovider --pyargs stevedore.tests \
			--ignore-glob="$site/*test_sphinxext.py"
		python3 -c "VER = '$VER'
$CHECK"
	]=],
		{ SRC = src, VER = version, CHECK = check }
	)
	return true
end
