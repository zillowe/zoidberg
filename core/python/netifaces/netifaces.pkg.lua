local version = ZOI.VERSION or "0.11.0"
local once = REQUIRE("once")
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256.
local sha512 =
	"a53110efb78c89c4d72d002104866253a4c085dd27ff9f41d4cfe3811cc5619e7585ceda4e91e83cdd0645c40c745c61d205708ee9a34427b35f437a48f148e5"

-- As Arch Linux's python-netifaces and Rocky Linux's python3-netifaces: a
-- wheel built from the sdist and installed with installer.
-- test() runs upstream's test.py (beyond Arch Linux, which runs no tests;
-- as Gentoo), then uses the module.

metadata({
	name = "netifaces",
	repo = "core/python",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Network interfaces' addresses, portably",
	website = "https://github.com/al45tair/netifaces",
	git = "https://github.com/al45tair/netifaces",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Alastair Houghton",
		website = "https://github.com/al45tair/netifaces",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-netifaces", pacman = "python-netifaces", apt = "python3-netifaces" },
	},
	tags = { "python", "library", "networking" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/n/netifaces/netifaces-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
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
			"zoi:@core/glibc",
			"zoi:@core/python",
		},
	},
})

local src = "netifaces-" .. version

function build()
	once.run("built", function()
		python.build(src, { skip_dependency_check = true })
	end)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- Beyond Arch Linux (no check()): upstream's test.py, as Gentoo runs it,
	-- which lists every interface's addresses and the gateways.
	sh.run(
		[[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		export PYTHONPATH="$site${PYTHONPATH:+:$PYTHONPATH}"
		cd "$SRC"
		python3 test.py
	]],
		{ SRC = src }
	)
	python.test_import({ "netifaces" })
	-- The module works, from the staged root.
	sh.run([[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site${PYTHONPATH:+:$PYTHONPATH}" python3 -c "$CHECK"
	]], { CHECK = "import netifaces; assert 'lo' in netifaces.interfaces()" })
	return true
end
