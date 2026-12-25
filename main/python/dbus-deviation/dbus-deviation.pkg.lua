local version = ZOI.VERSION or "0.6.1"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- PyPI sdists are not PGP-signed. The hash is the sha256 PyPI publishes for
-- the sdist (its JSON API).
local sha256 = "e06b88efe223885d2725df51cf7c9b7b463d1c6f04ea49d4690874318d0eb7a3"

-- As Arch Linux's python-dbus-deviation: D-Bus introspection XML parsing
-- and API-compatibility checks (hotdoc's D-Bus extension), a wheel built
-- with setuptools. Its setup.py asks for setuptools-git (git file lists
-- for sdists) and Sphinx at build time, neither used for a wheel from the
-- sdist: both are dropped. test() runs upstream's unit tests, as Arch.

metadata({
	name = "dbus-deviation",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Parse D-Bus introspection XML and process it in various ways",
	website = "https://tecnocode.co.uk/dbus-deviation/",
	git = "https://gitlab.com/pwithnall/dbus-deviation",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Philip Withnall",
		website = "https://tecnocode.co.uk/",
	},
	bins = { "dbus-interface-diff", "dbus-interface-vcs-helper" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "dbus-interface-diff" },
		hints = {
			dnf = "python3-dbus-deviation",
			pacman = "python-dbus-deviation",
			apt = "python3-dbusdeviation",
		},
	},
	tags = { "python", "library", "dbus", "cli" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/d/dbus-deviation/dbus-deviation-"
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
			"zoi:@core/python/lxml",
		},
	},
	-- What the package imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@core/python/lxml",
		},
	},
})

local src = "dbus-deviation-" .. version

function prepare()
	-- No setup_requires: setuptools would try to download them.
	sh.run(
		[[
		cd "$SRC"
		sed -i -e "/'setuptools_git >= 0.3',/d" -e "/^        'sphinx',$/d" setup.py
	]],
		{ SRC = src }
	)
end

function build()
	-- setuptools-git is not needed for a wheel built from the sdist.
	python.build(src, { skip_dependency_check = true })
end

function package()
	python.install(src)
	zlicense(src .. "/COPYING")
end

function test()
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		cd "$SRC"
		# Python 3.12 removed the assertEquals alias.
		sed -i 's/\bassertEquals\b/assertEqual/' dbusapi/tests/*.py
		PYTHONPATH="$site" python3 -m unittest discover -s dbusapi/tests
		PYTHONPATH="$site" python3 "$ROOT/usr/bin/dbus-interface-diff" --help > /dev/null
	]=],
		{ SRC = src }
	)
	return true
end
