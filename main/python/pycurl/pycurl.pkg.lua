local version = ZOI.VERSION or "7.49.1"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- Upstream's sdist from PyPI; the hash is Gentoo's Manifest, and the file's
-- sha256 matches the one PyPI publishes. Upstream does not PGP-sign it.
local sha512 =
	"43b38f87ff1ef838367adc00436cf61dd0079fe82b7f8fb35a69bc53beac782921be817626d7dea0461f3a5bf71abf9fcaaac20f960c29be779cae1ffb27a68a"

-- PycURL, Python bindings for libcurl, as Arch Linux's python-pycurl:
-- built as a wheel against the system libcurl and OpenSSL. Tornado's curl
-- HTTP client, which nvchecker uses, needs it. Upstream's tests need Flask,
-- flaky, pytest-run-parallel and vsftpd, which are not packaged; test()
-- fetches from a local server with the staged module instead.

metadata({
	name = "pycurl",
	repo = "main/python",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Python interface to libcurl",
	website = "https://pycurl.github.io/",
	git = "https://github.com/pycurl/pycurl",
	license = "LGPL-2.1-only OR MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Kjetil Jacobsen, Markus F.X.J. Oberhumer and Oleg Pudeyev",
		website = "https://github.com/pycurl/pycurl",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		hints = { dnf = "python3-pycurl", pacman = "python-pycurl", apt = "python3-pycurl" },
	},
	tags = { "python", "library", "http", "curl" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/p/pycurl/pycurl-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/openssl",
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
			"zoi:@core/curl",
			"zoi:@core/glibc",
			"zoi:@core/openssl",
			"zoi:@core/python",
		},
	},
})

local src = "pycurl-" .. version

function build()
	sh.run([[
		export PYCURL_SSL_LIBRARY=openssl
		cd "$SRC" && python -m build --wheel --no-isolation
	]], { SRC = src })
end

function package()
	python.install(src)
	zlicense(src .. "/COPYING-LGPL")
	zlicense(src .. "/COPYING-MIT")
end

function test()
	-- The staged module is linked to libcurl with OpenSSL and fetches a file
	-- from a server on the loopback interface.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 -P - "$VER" <<'PY'
import http.server, io, sys, threading
from importlib.metadata import version
assert version('pycurl') == sys.argv[1], version('pycurl')
import pycurl
assert 'openssl' in pycurl.version.lower(), pycurl.version

class Handler(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        self.send_response(200)
        self.end_headers()
        self.wfile.write(b'zoidberg')
    def log_message(self, *args):
        pass

server = http.server.HTTPServer(('127.0.0.1', 0), Handler)
threading.Thread(target=server.serve_forever, daemon=True).start()
body = io.BytesIO()
c = pycurl.Curl()
c.setopt(c.URL, 'http://127.0.0.1:%d/' % server.server_port)
c.setopt(c.PROXY, '')
c.setopt(c.WRITEDATA, body)
c.perform()
assert c.getinfo(c.RESPONSE_CODE) == 200
c.close()
server.shutdown()
assert body.getvalue() == b'zoidberg'
PY
	]=],
		{ VER = version }
	)
	return true
end
