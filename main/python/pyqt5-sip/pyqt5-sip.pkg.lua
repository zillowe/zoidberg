local version = ZOI.VERSION or "12.20.2"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- The PyPI source distribution; the hash matches Alpine Linux's APKBUILD
-- (sha512) and Arch Linux's (sha256). Upstream does not sign releases.
local sha512 =
	"5129412e9a8636b88c2fb9d633e168c3cdc82d1242b0743b74a9737e7f27b1241c5e981e700da64d6719951265773c0c39b3ab944e11a089ee609f31052b291e"

-- PyQt5.sip, the sip runtime module PyQt5's extension modules share,
-- built as Arch Linux's python-pyqt5-sip. Upstream has no tests; test()
-- imports the staged module and checks its ABI.

metadata({
	name = "pyqt5-sip",
	repo = "main/python",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "The sip module support for PyQt5",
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
		hints = { dnf = "python3-pyqt5-sip", pacman = "python-pyqt5-sip", apt = "python3-pyqt5.sip" },
	},
	tags = { "python", "qt", "library", "bindings" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/p/pyqt5_sip/pyqt5_sip-" .. version .. ".tar.gz",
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

local src = "pyqt5_sip-" .. version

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
assert version('PyQt5-sip') == sys.argv[1], version('PyQt5-sip')
from PyQt5 import sip
for name in ('wrapinstance', 'unwrapinstance', 'isdeleted', 'voidptr'):
    assert hasattr(sip, name), name
PY
	]=],
		{ VER = version }
	)
	return true
end
