local version = ZOI.VERSION or "3.5"
local once = REQUIRE("once")
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256.
local sha512 =
	"c8df5e50d952d5a6dcf1d9253a6ba953e9763c545a867da66c22c90dfa015aba0194f2a8f29a229d0a5f4dc8bfeeaaab8bcfda4066ed78a18b151bc05e6ae327"

-- As Arch Linux's python-pyserial and Rocky Linux's python3-pyserial: a
-- wheel built from the sdist and installed with installer.
-- Upstream's tests need pytest, which Zoidberg does not package yet; test()
-- imports and uses the module.

metadata({
	name = "pyserial",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Serial port access from Python",
	website = "https://github.com/pyserial/pyserial",
	git = "https://github.com/pyserial/pyserial",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Chris Liechti",
		website = "https://github.com/pyserial/pyserial",
	},
	bins = { "pyserial-miniterm", "pyserial-ports" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-pyserial", pacman = "python-pyserial", apt = "python3-pyserial" },
	},
	tags = { "python", "library", "serial", "hardware" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/p/pyserial/pyserial-" .. version .. ".tar.gz",
			sha512 = sha512,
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

local src = "pyserial-" .. version

function build()
	once.run("built", function()
		python.build(src, { skip_dependency_check = true })
	end)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE.txt")
end

function test()
	python.test_import({ "serial" })
	-- The module works, from the staged root.
	sh.run([[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site${PYTHONPATH:+:$PYTHONPATH}" python3 -c "$CHECK"
	]], { CHECK = "import serial; serial.serial_for_url('loop://', timeout=1).write(b'x')" })
	return true
end
