local version = ZOI.VERSION or "0.11.0.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- GitHub's archive of the v0.11.0.0 tag, as Arch Linux downloads it; the
-- hash matches Arch Linux's PKGBUILD (sha256). Upstream signs nothing.
local sha256 = "5c52a37211d55eeeaf5c06eacc8e8d49e9dacfd36a526d3534b4a5d5f5ee94d9"

-- pygdbmi, a parser for GDB's machine interface output, as Arch Linux's
-- python-pygdbmi. DrKonqi's GDB backtrace helpers use it.

metadata({
	name = "pygdbmi",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Parse gdb machine interface output with Python",
	website = "https://github.com/cs01/pygdbmi",
	git = "https://github.com/cs01/pygdbmi",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Chad Smith and the pygdbmi contributors",
		website = "https://github.com/cs01/pygdbmi",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "gdb", "debugging" },
	sources = {
		{
			url = "https://github.com/cs01/pygdbmi/archive/v" .. version .. ".tar.gz",
			name = "python-pygdbmi-" .. version .. ".tar.gz",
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
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gdb",
			"zoi:@core/python",
		},
	},
})

local src = "pygdbmi-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The packaged version, and the parser on a GDB/MI record.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('pygdbmi') == sys.argv[1], version('pygdbmi')
from pygdbmi import gdbmiparser
r = gdbmiparser.parse_response('^done,value="42"')
assert r['type'] == 'result' and r['message'] == 'done', r
assert r['payload'] == {'value': '42'}, r
PY
	]=],
		{ VER = version }
	)
	return true
end
