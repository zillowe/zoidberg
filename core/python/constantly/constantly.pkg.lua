local version = ZOI.VERSION or "23.10.4"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 =
	"14c99ec39cf5ec588d24818ca56909ed59c646093fbf1d061a8a6e6bec8e7258c64dafd346e0dbb8aeef35260fe1e03efa649150b60b1fd3e7865fa59e96ce49"
-- PyPI sdists are not PGP-signed. The hash matches Alpine Linux's APKBUILD
-- (sha512).

-- As Arch Linux's python-constantly (Twisted's symbolic constants): a wheel
-- built with setuptools and installed with installer. The build's
-- versioneer is not packaged: the sdist already carries the generated
-- version file, so prepare() gives setup.py the version itself.
--
-- Upstream's tests run under Twisted's trial, and Twisted depends on this
-- package, so test() checks the staged module instead.

metadata({
	name = "constantly",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Symbolic constants in Python",
	website = "https://github.com/twisted/constantly",
	git = "https://github.com/twisted/constantly",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Twisted Matrix Laboratories",
		website = "https://twisted.org/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-constantly", pacman = "python-constantly", apt = "python3-constantly" },
	},
	tags = { "python", "library", "constants" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/c/constantly/constantly-" .. version .. ".tar.gz",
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
		},
	},
})

local src = "constantly-" .. version

function prepare()
	-- versioneer (not packaged) only computes the version, which the sdist
	-- pins in constantly/_version.py already.
	sh.run([[printf 'from setuptools import setup\nsetup(version="%s")\n' "$VER" > "$SRC/setup.py"]], { SRC = src, VER = version })
end

function build()
	python.build(src, { skip_dependency_check = true })
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

local check = [==[
from importlib.metadata import version
from constantly import NamedConstant, Names, ValueConstant, Values
class Colour(Names):
    RED = NamedConstant()
    BLUE = NamedConstant()
class Code(Values):
    OK = ValueConstant(200)
assert Colour.lookupByName('RED') is Colour.RED and Colour.RED < Colour.BLUE
assert Code.lookupByValue(200) is Code.OK
assert version('constantly') == VER, version('constantly')]==]

function test()
	-- The staged module defines and looks up constants, at the packaged
	-- version.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		export PYTHONPATH="$site${PYTHONPATH:+:$PYTHONPATH}"
		python3 -c "VER = '$VER'
$CHECK"
	]=],
		{ SRC = src, VER = version, CHECK = check }
	)
	return true
end
