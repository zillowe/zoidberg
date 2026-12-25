local version = ZOI.VERSION or "0.24.5"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- The PyPI sdist, pinned by PyPI's published sha256. PyPI sdists are not
-- PGP-signed.
local sha256 = "4e7faaec419b81a902d057568101819f448972c0cf448bb9c22203e4fc6a8eb9"

-- As Arch Linux's python-pyudev: the ctypes bindings to libudev, which
-- libinput's Python tools and libwacom's tests use. Here rather than in
-- core/python: nothing in core uses it.

metadata({
	name = "pyudev",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Python bindings to libudev",
	website = "https://pyudev.readthedocs.io/",
	git = "https://github.com/pyudev/pyudev",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Sebastian Wiesner and the pyudev contributors",
		website = "https://github.com/pyudev/pyudev",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "udev", "hardware" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/p/pyudev/pyudev-" .. version .. ".tar.gz",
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
			-- libudev.so.1, loaded with ctypes
			"zoi:@core/systemd:libs",
		},
	},
})

local src = "pyudev-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/COPYING")
end

function test()
	-- The packaged version, and a udev context through libudev: the
	-- build machine's /sys is listed (it may hold no devices in a sandbox).
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('pyudev') == sys.argv[1], version('pyudev')
import pyudev
context = pyudev.Context()
assert context.sys_path == '/sys', context.sys_path
list(context.list_devices(subsystem='input'))
PY
	]=],
		{ VER = version }
	)
	return true
end
