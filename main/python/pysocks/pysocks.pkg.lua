local version = ZOI.VERSION or "1.7.1"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- The PyPI sdist; the hash was checked against PyPI's published sha256.
local sha512 =
	"cef4a5ce8c67fb485644696a23bf68a721db47f3211212de2d4431eaf9ebd26077dd5a06f6dfa7fde2dcb9d7c1ed551facd014e999929cb4d7b504972c464016"

-- PySocks, a SOCKS proxy client for Python's sockets, as Arch Linux's
-- python-pysocks. Requests (@core/python/requests) uses SOCKS proxies such as
-- Tor's through it.

metadata({
	name = "pysocks",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "SOCKS4, SOCKS5 and HTTP proxy client for Python",
	website = "https://github.com/Anorov/PySocks",
	git = "https://github.com/Anorov/PySocks",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Anorov and Dan Haim",
		website = "https://github.com/Anorov/PySocks",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		hints = { dnf = "python3-pysocks", pacman = "python-pysocks", apt = "python3-socks" },
	},
	tags = { "python", "library", "proxy", "socks", "networking" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/P/PySocks/PySocks-" .. version .. ".tar.gz",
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
		},
	},
})

local src = "PySocks-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests need third-party proxy servers: a connection goes
	-- through a small SOCKS5 server instead, with the name left to it.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 -P - "$VER" <<'PY'
import socket, sys, threading
import socks
assert socks.__version__ == sys.argv[1], socks.__version__
srv = socket.create_server(("127.0.0.1", 0))
seen = []
def serve():
    c, _ = srv.accept()
    f = c.makefile("rwb", 0)
    assert f.read(1) == b"\x05"
    f.read(f.read(1)[0])
    f.write(b"\x05\x00")
    assert f.read(4) == b"\x05\x01\x00\x03"
    seen.append(f.read(f.read(1)[0]))
    seen.append(int.from_bytes(f.read(2), "big"))
    f.write(b"\x05\x00\x00\x01" + bytes(6))
    f.write(f.read(4)[::-1])
threading.Thread(target=serve, daemon=True).start()
s = socks.socksocket()
s.settimeout(10)
s.set_proxy(socks.SOCKS5, "127.0.0.1", srv.getsockname()[1], rdns=True)
s.connect(("zillowe.example", 443))
s.sendall(b"zoi!")
assert s.recv(4) == b"!ioz"
assert seen == [b"zillowe.example", 443], seen
PY
	]=],
		{ VER = version }
	)
	return true
end
