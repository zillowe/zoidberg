local version = ZOI.VERSION or "1.25.1"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag, as Arch Linux builds it; the hash
-- matches Arch Linux's PKGBUILD (sha512). Upstream signs nothing.
local sha512 =
	"0fac24fd47acab64951bfe5e3854d90338b8bb5a64324638e7831a0c76b36d06775a44460ab39e93163dd2d669acb649e9ffece63bea96d815d8a660317342b7"

-- yarl, the URL library of aiohttp, as Arch Linux's python-yarl: its
-- quoting C extension generated with Cython by upstream's in-tree build
-- backend (which needs expandvars). Upstream's tests run in test() as
-- Arch Linux runs them.

metadata({
	name = "yarl",
	repo = "main/python",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Yet another URL library",
	website = "https://github.com/aio-libs/yarl",
	git = "https://github.com/aio-libs/yarl",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Andrew Svetlov and the aio-libs contributors",
		website = "https://github.com/aio-libs/yarl",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		hints = { dnf = "python3-yarl", pacman = "python-yarl", apt = "python3-yarl" },
	},
	tags = { "python", "library", "url", "http" },
	sources = {
		{
			url = "https://github.com/aio-libs/yarl/archive/v" .. version .. "/yarl-" .. version .. ".tar.gz",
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
					"zoi:@core/python/cython",
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
					"zoi:@main/python/expandvars",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/python/idna",
			"zoi:@main/python/multidict",
			"zoi:@main/python/propcache",
			"zoi:@core/python/hypothesis",
			"zoi:@core/python/pytest",
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/python",
			"zoi:@core/python/idna",
			"zoi:@main/python/multidict",
			"zoi:@main/python/propcache",
		},
	},
})

local src = "yarl-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests (as Arch Linux's check()) against the staged
	-- package, which must have its C extension; then URL building and
	-- IDNA hosts.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		ls "$site"/yarl/_quoting_c*.so >/dev/null
		(cd "$SRC" && PYTHONPATH="$site" python3 -P -m pytest -q -p no:cacheprovider \
			--override-ini="addopts=" tests)
		PYTHONPATH="$site" python3 -P - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('yarl') == sys.argv[1], version('yarl')
from yarl import URL
u = URL('https://example.org/a b') / 'c' % {'q': 'zoi vpn'}
assert str(u) == 'https://example.org/a%20b/c?q=zoi+vpn', str(u)
assert URL('http://bücher.example/').raw_host == 'xn--bcher-kva.example'
PY
	]=],
		{ SRC = src, VER = version }
	)
	return true
end
