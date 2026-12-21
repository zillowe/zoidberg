local version = ZOI.VERSION or "5.3.2"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 =
	"1f06050331c90bd5cf32421779b3db46dd2d106dc0c1708cdaa3f0780d3498c4d3fef0cf0ab04edcc1c8b608207b4be097911944729686313e6843bc3b4dba37"
-- GitHub's archive of the 5.3.2 tag; the hash matches Alpine Linux's
-- APKBUILD (sha512). Upstream signs nothing.

-- As Arch Linux's python-decorator: a wheel built with setuptools and
-- installed with installer, and upstream's tests (as Alpine Linux runs
-- them).

metadata({
	name = "decorator",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Decorators for Humans",
	website = "https://github.com/micheles/decorator",
	git = "https://github.com/micheles/decorator",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Michele Simionato",
		website = "https://github.com/micheles",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-decorator", pacman = "python-decorator", apt = "python3-decorator" },
	},
	tags = { "python", "library", "decorators" },
	sources = {
		{
			url = "https://github.com/micheles/decorator/archive/refs/tags/" .. version .. ".tar.gz",
			name = "decorator-" .. version .. ".tar.gz",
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
		},
	},
})

local src = "decorator-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE.txt")
end

local check = [==[
from importlib.metadata import version
from inspect import signature
from decorator import decorator
@decorator
def twice(f, *args, **kw):
    return 2 * f(*args, **kw)
@twice
def add(a, b=1):
    return a + b
assert add(2) == 6 and str(signature(add)) == '(a, b=1)'
assert version('decorator') == VER, version('decorator')]==]

function test()
	-- Upstream's tests against the staged module (the tree keeps its copy
	-- under src/); then a decorator keeps its function's signature.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		export PYTHONPATH="$site${PYTHONPATH:+:$PYTHONPATH}"
		cd "$SRC"
		PYTHONDONTWRITEBYTECODE=1 python3 tests/test.py -v
		python3 -c "VER = '$VER'
$CHECK"
	]=],
		{ SRC = src, VER = version, CHECK = check }
	)
	return true
end
