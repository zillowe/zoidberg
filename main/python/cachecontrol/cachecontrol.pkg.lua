local version = ZOI.VERSION or "0.15.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- The PyPI sdist; the hash is PyPI's published sha256 (its JSON API).
-- PyPI sdists are not PGP-signed (Arch Linux builds the git tag).
local sha256 = "52157b539eb64d85c8c793660e86cf05cf95fad7b98c8ef6846e4a0ddffdb193"

-- CacheControl, httplib2's HTTP caching for requests, as Arch Linux's
-- python-cachecontrol (built with the uv_build backend, @main/uv:build),
-- with its file cache (filelock). Inkscape's extension manager and clip
-- art importer cache their downloads with it. Upstream's tests need
-- CherryPy and other modules that are not packaged, so test() serves a
-- cacheable response locally and checks it is answered from the cache.

metadata({
	name = "cachecontrol",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "httplib2 caching for requests",
	website = "https://github.com/psf/cachecontrol",
	git = "https://github.com/psf/cachecontrol",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Eric Larson and the CacheControl contributors",
		website = "https://github.com/psf/cachecontrol",
	},
	bins = { "doesitcache" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		hints = { dnf = "python3-cachecontrol", pacman = "python-cachecontrol", apt = "python3-cachecontrol" },
	},
	tags = { "python", "library", "http", "cache" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/c/cachecontrol/cachecontrol-" .. version .. ".tar.gz",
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
					"zoi:@core/python/installer",
					"zoi:@main/uv:build",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/python/requests",
			"zoi:@core/python/urllib3",
			"zoi:@main/python/filelock",
			"zoi:@main/python/msgpack",
		},
	},
	-- What the package imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@core/python/requests",
			"zoi:@core/python/urllib3",
			"zoi:@main/python/filelock",
			"zoi:@main/python/msgpack",
		},
	},
})

local src = "cachecontrol-" .. version

function build()
	-- Its bound on uv_build is only caution about newer versions.
	sh.run([[sed -i 's/"uv_build\(>=[0-9.]*\),<[0-9.]*"/"uv_build\1"/' "$SRC/pyproject.toml"]], { SRC = src })
	sh.run([[grep -q '"uv_build>=[0-9.]*"' "$SRC/pyproject.toml"]], { SRC = src })
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE.txt")
end

function test()
	-- The staged package: a response with max-age from a local server is
	-- fetched once, then answered from the file cache.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		test -x "$ROOT/usr/bin/doesitcache"
		PYTHONPATH="$site" python3 -P - "$VER" <<'PY'
import sys, threading
from http.server import BaseHTTPRequestHandler, HTTPServer
from importlib.metadata import version
assert version('CacheControl') == sys.argv[1], version('CacheControl')
import requests
from cachecontrol import CacheControl
from cachecontrol.caches.file_cache import FileCache

hits = []
class H(BaseHTTPRequestHandler):
    def do_GET(self):
        hits.append(self.path)
        self.send_response(200)
        self.send_header('Cache-Control', 'max-age=3600')
        self.send_header('Content-Length', '3')
        self.end_headers()
        self.wfile.write(b'zoi')
    def log_message(self, *a):
        pass

srv = HTTPServer(('127.0.0.1', 0), H)
threading.Thread(target=srv.serve_forever, daemon=True).start()
url = f'http://127.0.0.1:{srv.server_address[1]}/x'
s = CacheControl(requests.Session(), cache=FileCache('webcache'))
assert s.get(url).text == 'zoi'
r = s.get(url)
assert r.text == 'zoi' and r.from_cache and len(hits) == 1, hits
srv.shutdown()
PY
	]=],
		{ VER = version }
	)
	return true
end
