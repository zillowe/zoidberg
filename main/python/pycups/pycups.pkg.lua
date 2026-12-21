local version = ZOI.VERSION or "2.0.4"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- Upstream's sdist from PyPI; the hash matches Gentoo's Manifest and Alpine
-- Linux's APKBUILD (SHA512). Arch Linux builds GitHub's archive of the same
-- tag. Upstream signs nothing.
local sha512 =
	"d22148856c8cff4f30e6b7ab0d32d184e8b48358158f28735f0efe4c6e80fd0ea2a5ece87db3eada152f05435fb64c05f1c066bc7bda0649fbddcf5221d66161"

-- pycups, Python bindings for libcups (the cups C extension), as Arch
-- Linux's python-pycups: built as a wheel against @main/cups.
-- system-config-printer (@main/system-config-printer) talks to CUPS with
-- it. Upstream has no tests that run without a CUPS server; test() imports
-- the staged module.

metadata({
	name = "pycups",
	repo = "main/python",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Python bindings for libcups",
	website = "https://github.com/OpenPrinting/pycups",
	git = "https://github.com/OpenPrinting/pycups",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Tim Waugh, Zdenek Dohnal and OpenPrinting",
		website = "https://openprinting.github.io/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-cups", pacman = "python-pycups", apt = "python3-cups" },
	},
	tags = { "python", "library", "printing", "cups" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/p/pycups/pycups-" .. version .. ".tar.gz",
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
					"zoi:@main/cups:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/python",
			"zoi:@main/cups:libs",
		},
	},
})

local src = "pycups-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/COPYING")
end

function test()
	-- The staged extension loads, linked with libcups, and exposes the
	-- CUPS API (no server is needed for the constants and the version).
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		readelf -d "$(ls "$site"/cups*.so)" | grep -q 'libcups\.so'
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('pycups') == sys.argv[1], version('pycups')
import cups
assert cups.IPP_PRINTER_IDLE == 3
assert hasattr(cups, 'Connection')
PY
	]=],
		{ VER = version }
	)
	return true
end
