local version = ZOI.VERSION or "1.1.4"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 =
	"4daceea4f30ce181e871167d304bd7af9d504364f55d42f8025770f2efe7e833d018aed681c8733d653d4de90db3433e999c56bccd4675f81e66d1cc4023e418"
-- PyPI sdists are not PGP-signed. The hash matches Alpine Linux's
-- APKBUILD (sha512).

-- As Arch Linux's python-httpretty: a wheel built from the sdist and
-- installed with installer, with Arch Linux's library fixes (upstream's
-- socket.shutdown mock for urllib3 2.3, and Fedora's Python 3.14 patch for
-- datetime.utcnow). Arch's test-only patches are left out: upstream's
-- tests need sure, tornado, boto3, eventlet and more, which Zoidberg does
-- not package; test() mocks requests with the staged package.

metadata({
	name = "httpretty",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "HTTP client mock for Python",
	website = "https://httpretty.readthedocs.io/",
	git = "https://github.com/gabrielfalcao/HTTPretty",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Gabriel Falcão",
		website = "https://github.com/gabrielfalcao/HTTPretty",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-httpretty", pacman = "python-httpretty", apt = "python3-httpretty" },
	},
	tags = { "python", "library", "testing", "http" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/h/httpretty/httpretty-" .. version .. ".tar.gz",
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
					"zoi:@core/patch",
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
			"zoi:@core/python/urllib3",
		},
	},
	test = {
		required = {
			"zoi:@core/python/urllib3",
			"zoi:@core/python/requests",
		},
	},
})

local src = "httpretty-" .. version

function prepare()
	sh.run(
		[[
		for p in 0001-urllib3-2.3-socket-shutdown.patch 0002-python-3.14-utcnow.patch; do
			patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/$p"
		done
	]],
		{ SRC = src }
	)
end

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/COPYING")
end

local check = [==[
import urllib.request
import httpretty, requests
with httpretty.enabled(allow_net_connect=False):
    httpretty.register_uri(httpretty.GET, 'http://zoi.invalid/x', body='hello', status=202)
    assert urllib.request.urlopen('http://zoi.invalid/x').read() == b'hello'
    r = requests.get('http://zoi.invalid/x')
    assert r.status_code == 202 and r.text == 'hello'
    assert httpretty.last_request().path == '/x']==]

function test()
	-- Requests with urllib and requests (urllib3) to a mocked URL get the
	-- registered answer, without network access.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 -c "$CHECK"
	]=],
		{ SRC = src, VER = version, CHECK = check }
	)
	return true
end
