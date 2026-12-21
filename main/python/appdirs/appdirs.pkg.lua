local version = ZOI.VERSION or "1.4.4"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- PyPI sdists are not PGP-signed. The hash is the sha256 PyPI publishes for
-- the sdist (its JSON API).
local sha256 = "7d5d0167b2b1ba821647616af46a749d1c653740dd0d2415100fe26e27afdf41"

-- As Arch Linux's python-appdirs: platform-specific user directories (hotdoc
-- uses it), a wheel built with setuptools. test() runs upstream's tests.

metadata({
	name = "appdirs",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "A small Python module for determining appropriate platform-specific dirs",
	website = "https://github.com/ActiveState/appdirs",
	git = "https://github.com/ActiveState/appdirs",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Trent Mick and Sridhar Ratnakumar",
		website = "https://github.com/ActiveState",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = {
			dnf = "python3-appdirs",
			pacman = "python-appdirs",
			apt = "python3-appdirs",
		},
	},
	tags = { "python", "library", "xdg" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/a/appdirs/appdirs-"
				.. version
				.. ".tar.gz",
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
		},
	},
})

local src = "appdirs-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE.txt")
end

function test()
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		cd "$SRC"
		PYTHONPATH="$site" python3 -m unittest discover -s test
		PYTHONPATH="$site" XDG_DATA_HOME=/zoi python3 -c 'import appdirs; assert appdirs.user_data_dir("probe") == "/zoi/probe"'
	]=],
		{ SRC = src }
	)
	return true
end
