local version = ZOI.VERSION or "2.3.1"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha256 =
	"67f4b9c50da0dedf52af349e7749a80a9057a5031199791b906c3bb3ae878960"
-- PyPI sdists are not PGP-signed. The sha256 is the one PyPI publishes
-- for the sdist (Alpine Linux is at 2.3.0; Arch Linux builds the git tag).

-- As Arch Linux's python-iniconfig: a wheel built from the sdist and
-- installed with installer, and upstream's tests (with pytest, which
-- depends on this module: a test dependency only).

-- First build: while true, the build goes without pytest (it needs this
-- module, and neither was published before): test() skips upstream's
-- tests and only parses a file. The dependencies only the full build has
-- are wrapped in full_build_only(...), last in their lists. Set false
-- after the first publish (history rewrite second pass).
local first_build = false

-- Its arguments, or nothing while first_build is true.
local function full_build_only(...)
	if first_build then
		return
	end
	return ...
end

metadata({
	name = "iniconfig",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Brain-dead simple config-ini parsing",
	website = "https://github.com/pytest-dev/iniconfig",
	git = "https://github.com/pytest-dev/iniconfig",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Ronny Pfannschmidt and Holger Krekel",
		website = "https://github.com/pytest-dev/iniconfig",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-iniconfig", pacman = "python-iniconfig", apt = "python3-iniconfig" },
	},
	tags = { "python", "library", "config" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/i/iniconfig/iniconfig-" .. version .. ".tar.gz",
			sha256 = sha256,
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
					"zoi:@core/python/setuptools-scm",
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
	-- (The whole group: an empty list would not be a list.)
	test = full_build_only({
		required = {
			"zoi:@core/python/pytest",
		},
	}),
})

local src = "iniconfig-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

local check = [==[
import iniconfig
c = iniconfig.IniConfig('x.ini', data='[zoi]\nname = parlex\n')
assert c['zoi']['name'] == 'parlex']==]

function test()
	-- Upstream's tests against the staged package (not on the first build,
	-- see first_build); then it parses a file.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		if [ "$FIRST_BUILD" = 0 ]; then
			cd "$SRC"
			PYTHONPATH="$site" python3 -m pytest -p no:cacheprovider testing
			cd - >/dev/null
		fi
		PYTHONPATH="$site" python3 -c "$CHECK"
	]=],
		{
			SRC = src,
			VER = version,
			CHECK = check,
			FIRST_BUILD = first_build and "1" or "0",
		}
	)
	return true
end
