local version = ZOI.VERSION or "8.7"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 =
	"a299c6d7a057eeed620dbc5314c0358d704d3edd7c23ccb60e6daac1f26ccbd0b9fcfb6e870e9a58e550de2354c17c61281607450b8acb7630bbccfbf3fbe516"
-- PyPI sdists are not PGP-signed. The hash matches Alpine Linux's
-- APKBUILD (sha512).

-- As Arch Linux's python-zope-interface: a wheel built from the sdist
-- (with its C optimizations) and installed with installer, and upstream's
-- unit tests run from the staged package with zope.testrunner, as Arch
-- Linux runs them (its zope.event and zope.testing check dependencies are
-- not packaged; the tests that use them skip themselves).

-- First build: while true, the build goes without zope.testrunner (it
-- needs this package, and neither was published before): test() skips
-- upstream's unit tests and only loads the C optimizations and declares an
-- interface. The dependencies only the full build has are wrapped in
-- full_build_only(...), last in their lists. Set false after the first
-- publish (history rewrite second pass).
local first_build = false

-- Its arguments, or nothing while first_build is true.
local function full_build_only(...)
	if first_build then
		return
	end
	return ...
end

metadata({
	name = "zope-interface",
	repo = "core/python",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Interfaces for Python",
	website = "https://zopeinterface.readthedocs.io/",
	git = "https://github.com/zopefoundation/zope.interface",
	license = "ZPL-2.1",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Zope Foundation and contributors",
		website = "https://github.com/zopefoundation/zope.interface",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-zope-interface", pacman = "python-zope-interface", apt = "python3-zope.interface" },
	},
	tags = { "python", "library", "interfaces" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/z/zope.interface/zope_interface-" .. version .. ".tar.gz",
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
					"zoi:@core/gzip",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/glibc",
		},
	},
	-- (The whole group: an empty list would not be a list.)
	test = full_build_only({
		required = {
			"zoi:@core/python/zope-testrunner",
		},
	}),
})

local src = "zope_interface-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE.txt")
end

local check = [==[
import zope.interface._zope_interface_coptimizations
from zope.interface import Interface, implementer
class IZ(Interface):
    pass
@implementer(IZ)
class Z:
    pass
assert IZ.providedBy(Z()) and IZ.implementedBy(Z)]==]

function test()
	-- Upstream's unit tests with zope.testrunner (as Arch Linux), from the
	-- staged package (the source tree lacks the compiled extension); then
	-- the C optimizations load and an interface declaration works.
	-- zope.testrunner itself depends on zope.interface: it is only
	-- installed for test(), from the published package (not on the first
	-- build, see first_build).
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		cd "$site"
		if [ "$FIRST_BUILD" = 0 ]; then
			PYTHONPATH="$site" python3 -m zope.testrunner -vc --test-path "$site" --package zope.interface
		fi
		python3 -c "$CHECK"
		find "$site" -name '__pycache__' -type d -prune -exec rm -rf {} +
		cd - >/dev/null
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
