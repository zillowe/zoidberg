local version = ZOI.VERSION or "0.5.1"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- GitHub's archive of the v0.5.1 tag, as Arch Linux and Alpine Linux
-- download it; the hash matches Alpine Linux's sha512sums (Arch Linux's
-- sha256sums list the same archive). Upstream signs nothing.
local sha512 =
	"c5cb34f35fb5bc7ffb88c19eb3262dedbf6231c0ee2871dccbc0f9497193d8209fc20703d451a2bb41a5ff913e63abf7481f7a8f9886c953724e9cf71c34cb74"

-- The WHATWG Encoding standard's labels and decoders for Python, as Arch
-- Linux's python-webencodings. html5lib needs it (Qt WebEngine's build
-- checks for html5lib).

metadata({
	name = "webencodings",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "A Python implementation of the WHATWG Encoding standard",
	website = "https://github.com/gsnedders/python-webencodings",
	git = "https://github.com/gsnedders/python-webencodings",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Simon Sapin and the webencodings contributors",
		website = "https://github.com/gsnedders/python-webencodings",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "web", "encoding" },
	sources = {
		{
			url = "https://github.com/gsnedders/python-webencodings/archive/v" .. version .. ".tar.gz",
			name = "python-webencodings-" .. version .. ".tar.gz",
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
					-- upstream's tests
					"zoi:@core/python/pytest",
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

local src = "python-webencodings-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests, then the packaged module resolving a label.
	sh.run(
		[=[
		(cd "$SRC/webencodings" && python3 -m pytest -q tests.py)
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('webencodings') == sys.argv[1], version('webencodings')
import webencodings
assert webencodings.lookup('latin1').name == 'windows-1252'
assert webencodings.decode(b'\xe9', 'utf-8', errors='replace')[0] == '\ufffd'
PY
	]=],
		{ SRC = src, VER = version }
	)
	return true
end
