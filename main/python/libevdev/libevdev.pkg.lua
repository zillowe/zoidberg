local version = ZOI.VERSION or "0.13.1"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- The PyPI sdist, pinned by PyPI's published sha256. PyPI sdists are not
-- PGP-signed.
local sha256 = "dc3369cd1401767b9ecb1117cd6b73faba9038e3bd9e1695a710a9e9d9415e8d"

-- As Arch Linux's python-libevdev: the ctypes bindings to libevdev, which
-- libinput's Python tools (libinput record, replay, measure) and libwacom's
-- tests use. Here rather than in core/python: nothing in core uses it.

metadata({
	name = "libevdev",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Python wrapper for libevdev",
	website = "https://python-libevdev.readthedocs.io/",
	git = "https://gitlab.freedesktop.org/libevdev/python-libevdev",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Peter Hutterer",
		website = "https://gitlab.freedesktop.org/libevdev/python-libevdev",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "input", "evdev" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/l/libevdev/libevdev-" .. version .. ".tar.gz",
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
					"zoi:@core/python/hatchling",
					"zoi:@core/python/installer",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			-- loaded with ctypes
			"zoi:@main/libevdev",
		},
	},
	test = {
		required = {
			"zoi:@main/libevdev",
		},
	},
})

local src = "libevdev-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/COPYING")
end

function test()
	-- The packaged version, and event codes looked up through the C
	-- library (ctypes loads libevdev.so.2).
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('libevdev') == sys.argv[1], version('libevdev')
import libevdev
assert libevdev.EV_KEY.KEY_A.value == 30, libevdev.EV_KEY.KEY_A
assert libevdev.evbit('KEY_A') is libevdev.EV_KEY.KEY_A
assert libevdev.EV_REL.REL_X.name == 'REL_X'
PY
	]=],
		{ VER = version }
	)
	return true
end
