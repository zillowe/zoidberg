local version = ZOI.VERSION or "7.1.3"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 =
	"d0a257f96fa8381656fc1c468adfaa6da7078f17e462acd9318b84b9e52011c8553eb9cfc7f4c241edcc3cf975da585656be837784d16c5f9a013430b61c2ffb"
-- PyPI sdists are not PGP-signed. The hash matches Alpine Linux's APKBUILD
-- (sha512).

-- As Arch Linux's python-pbr (OpenStack's setuptools extension; stevedore
-- builds with it): a wheel built with setuptools and installed with
-- installer. Upstream's tests need stestr, testscenarios and testresources,
-- not packaged; test() checks the staged module and program.

metadata({
	name = "pbr",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Python Build Reasonableness",
	website = "https://docs.openstack.org/pbr/latest/",
	git = "https://opendev.org/openstack/pbr",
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
	bins = { "pbr" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-pbr", pacman = "python-pbr", apt = "python3-pbr" },
	},
	tags = { "python", "library", "packaging" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/p/pbr/pbr-" .. version .. ".tar.gz",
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
			"zoi:@core/python/setuptools",
		},
	},
})

local src = "pbr-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

local check = [==[
from importlib.metadata import version
import pbr.version
assert pbr.version.VersionInfo('pbr').version_string() == VER
assert version('pbr') == VER, version('pbr')]==]

function test()
	-- The staged module reports its version; its program runs.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		export PYTHONPATH="$site${PYTHONPATH:+:$PYTHONPATH}"
		"$ROOT/usr/bin/pbr" --version >/dev/null
		python3 -c "VER = '$VER'
$CHECK"
	]=],
		{ SRC = src, VER = version, CHECK = check }
	)
	return true
end
