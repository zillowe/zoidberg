local version = ZOI.VERSION or "13.13.1"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- The PyPI source distribution; the hash matches Arch Linux's PKGBUILD
-- (sha256). Upstream does not sign releases.
local sha256 = "83c3c9cb93b6c631af7048084fb0f234b610a01edbf9b2b44c4ee4bda4197efe"

-- PyQt6.sip, the sip runtime module PyQt6's extension modules share,
-- built as Arch Linux's python-pyqt6-sip. Upstream has no tests; test()
-- imports the staged module and checks its ABI.

metadata({
	name = "pyqt6-sip",
	repo = "main/python",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "The sip module support for PyQt6",
	website = "https://www.riverbankcomputing.com/software/pyqt/",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Riverbank Computing",
		website = "https://www.riverbankcomputing.com/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-pyqt6-sip", pacman = "python-pyqt6-sip", apt = "python3-pyqt6.sip" },
	},
	tags = { "python", "qt", "library", "bindings" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/p/pyqt6_sip/pyqt6_sip-" .. version .. ".tar.gz",
			sha256 = sha256,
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

local src = "pyqt6_sip-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The packaged version, and the module's API.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('PyQt6-sip') == sys.argv[1], version('PyQt6-sip')
from PyQt6 import sip
for name in ('wrapinstance', 'unwrapinstance', 'isdeleted', 'voidptr'):
    assert hasattr(sip, name), name
PY
	]=],
		{ VER = version }
	)
	return true
end
