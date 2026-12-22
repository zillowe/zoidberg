local version = ZOI.VERSION or "2.34.2"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "106d99c51c7e76d35e27dd64988afb0cc339d4f05fabb3ba1a2480e34744b4a66393e0c7873d236a9f220f6a8990d5a45a251cdbe9ce25f01e1591e693b6c9e7"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256 and Gentoo's Manifest.

metadata({
	name = "requests",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Python HTTP for Humans",
	website = "https://requests.readthedocs.io/",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The requests developers",
		website = "https://requests.readthedocs.io/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "http", "networking" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/r/requests/requests-" .. version .. ".tar.gz",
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
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/python/certifi",
			"zoi:@core/python/charset-normalizer",
			"zoi:@core/python/idna",
			"zoi:@core/python/urllib3",
		},
	},
	-- What the package imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@core/python/certifi",
			"zoi:@core/python/charset-normalizer",
			"zoi:@core/python/idna",
			"zoi:@core/python/urllib3",
		},
	},
})

local src = "requests-" .. version

function build()
	python.build(src, { skip_dependency_check = true })
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The packaged version, and a GET to an HTTP server on the loopback
	-- interface, its JSON body decoded.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('requests') == sys.argv[1], version('requests')
import http.server, json, threading
import requests
class H(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        body = json.dumps({"path": self.path}).encode()
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)
    def log_message(self, *a): pass
srv = http.server.HTTPServer(("127.0.0.1", 0), H)
threading.Thread(target=srv.serve_forever, daemon=True).start()
r = requests.get(f"http://127.0.0.1:{srv.server_port}/zoi", params={"q": "berg"}, timeout=10)
assert r.status_code == 200 and r.json() == {"path": "/zoi?q=berg"}, r.text
srv.shutdown()
PY
	]=],
		{ VER = version }
	)
	return true
end
