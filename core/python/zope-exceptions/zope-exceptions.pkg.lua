local version = ZOI.VERSION or "6.1"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 =
	"e85f87d40bbd767be82d2ee2acfee81aa5a45f2b38b78ff267c9ea20b8d43e97733ca8e3b093ea0fff5c10dbd35da8901069d8d7dc305822003410da14086f8f"
-- GitHub's archive of the 6.1 tag; the hash matches Alpine Linux's APKBUILD
-- (sha512). Upstream signs nothing. Arch Linux builds the same tag from
-- git.

-- As Arch Linux's python-zope-exceptions (zope.testrunner's exception
-- formatting): a wheel built with setuptools and installed with installer.
-- Upstream's tests run under zope.testrunner, which depends on this
-- package; test() formats a traceback with the staged module instead.

metadata({
	name = "zope-exceptions",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Zope Exceptions",
	website = "https://github.com/zopefoundation/zope.exceptions",
	git = "https://github.com/zopefoundation/zope.exceptions",
	license = "ZPL-2.1",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Zope Foundation and contributors",
		website = "https://github.com/zopefoundation/zope.exceptions",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-zope-exceptions", pacman = "python-zope-exceptions", apt = "python3-zope.exceptions" },
	},
	tags = { "python", "library", "zope" },
	sources = {
		{
			url = "https://github.com/zopefoundation/zope.exceptions/archive/refs/tags/" .. version .. ".tar.gz",
			name = "zope.exceptions-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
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
			"zoi:@core/python/zope-interface",
		},
	},
	-- What the package imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@core/python/zope-interface",
		},
	},
})

local src = "zope.exceptions-" .. version

function build()
	-- (setuptools 82 and later build it too; the project asks for an older one.)
	python.build(src, { skip_dependency_check = true })
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE.txt")
end

local check = [==[
from importlib.metadata import version
from zope.exceptions.exceptionformatter import format_exception
try:
    1 / 0
except ZeroDivisionError as e:
    text = ''.join(format_exception(type(e), e, e.__traceback__))
assert 'ZeroDivisionError' in text, text
assert version('zope.exceptions') == VER, version('zope.exceptions')]==]

function test()
	-- A traceback formats with the staged module.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		export PYTHONPATH="$site${PYTHONPATH:+:$PYTHONPATH}"
		python3 -c "VER = '$VER'
$CHECK"
	]=],
		{ SRC = src, VER = version, CHECK = check }
	)
	return true
end
