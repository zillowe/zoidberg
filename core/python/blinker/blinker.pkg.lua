local version = ZOI.VERSION or "1.9.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 =
	"587eaead4750eb742209703d792498293579dc55afc855498066b49a067527b6b3eccbe9a35ddbacc2cb1b7ced0bb3bb7a5716dba82d87b434a6ca8281bd76e5"
-- PyPI sdists are not PGP-signed. The hash matches Alpine Linux's
-- APKBUILD and Arch Linux's PKGBUILD (sha512).

-- As Arch Linux's python-blinker: a wheel built from the sdist and
-- installed with installer, and upstream's tests, the async ones with
-- pytest-asyncio.

metadata({
	name = "blinker",
	repo = "core/python",
	version = version,
	revision = "2",
	description = "Fast, simple object-to-object and broadcast signaling",
	website = "https://blinker.readthedocs.io/",
	git = "https://github.com/pallets-eco/blinker",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jason Kirtland and the Pallets community",
		website = "https://github.com/pallets-eco/blinker",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-blinker", pacman = "python-blinker", apt = "python3-blinker" },
	},
	tags = { "python", "library", "signals" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/b/blinker/blinker-" .. version .. ".tar.gz",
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
					"zoi:@core/python/flit-core",
					"zoi:@core/python/installer",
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
	test = {
		required = {
			"zoi:@core/python/pytest",
			"zoi:@core/python/pytest-asyncio",
		},
	},
})

local src = "blinker-" .. version

function build()
	-- (flit_core 4 builds it too; the project asks for an older one.)
	python.build(src, { skip_dependency_check = true })
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE.txt")
end

local check = [==[
from blinker import signal
got = []
s = signal('zoi')
# (A signal keeps only a weak reference to its receivers.)
def receiver(sender, **kw):
    got.append((sender, kw))
s.connect(receiver)
s.send('parlex', n=1)
assert got == [('parlex', {'n': 1})]]==]

function test()
	-- Upstream's tests against the staged package; then a signal reaches
	-- its receiver. pytest-asyncio warns when its loop scope is not set, and
	-- the project makes warnings errors.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		cd "$SRC"
		PYTHONPATH="$site" python3 -m pytest -p no:cacheprovider \
			-o asyncio_default_fixture_loop_scope=function
		cd - >/dev/null
		PYTHONPATH="$site" python3 -c "$CHECK"
	]=],
		{ SRC = src, VER = version, CHECK = check }
	)
	return true
end
