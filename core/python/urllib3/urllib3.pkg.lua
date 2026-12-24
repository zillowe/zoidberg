local version = ZOI.VERSION or "2.8.1"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "9c89af41d908f60023ca6c9fcf47e75e4f0e1dc7dec0a77d2c2bec89418c2af3bc3cbb94d171bb38c3f26480dd39bd1f6f91872464e624411c05bfaa213df1a6"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256.

metadata({
	name = "urllib3",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "HTTP library with thread-safe connection pooling, file post, and more",
	website = "https://urllib3.readthedocs.io/",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The urllib3 developers",
		website = "https://urllib3.readthedocs.io/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "http", "networking" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/u/urllib3/urllib3-" .. version .. ".tar.gz",
			sha512 = sha512,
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
					"zoi:@core/python/hatchling",
					"zoi:@core/python/hatch-vcs",
					"zoi:@core/python/setuptools-scm",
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

local src = "urllib3-" .. version

function build()
	python.build(src, { skip_dependency_check = true })
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE.txt")
end

function test()
	-- The packaged version, and a GET to an HTTP server on the loopback
	-- interface through a connection pool.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('urllib3') == sys.argv[1], version('urllib3')
import http.server, threading
import urllib3
class H(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        self.send_response(200)
        self.send_header("Content-Length", "3")
        self.end_headers()
        self.wfile.write(b"zoi")
    def log_message(self, *a): pass
srv = http.server.HTTPServer(("127.0.0.1", 0), H)
threading.Thread(target=srv.serve_forever, daemon=True).start()
r = urllib3.PoolManager().request("GET", f"http://127.0.0.1:{srv.server_port}/", timeout=10)
assert r.status == 200 and r.data == b"zoi"
srv.shutdown()
PY
	]=],
		{ VER = version }
	)
	return true
end
