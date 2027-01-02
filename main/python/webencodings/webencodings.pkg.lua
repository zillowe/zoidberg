local version = ZOI.VERSION or "0.6.1"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- GitHub's archive of the release's tag, pinned by hash. Upstream signs
-- nothing.
local sha512 =
	"40f60d290d374b1a80392d94bb2f7699b978b605eb39078d67053f751ae60662affce1e2518c9ef51851e491bce269ed8f3ce87152af76e20e2c6bbb7e203ae7"

-- The WHATWG Encoding standard's labels and decoders for Python, as Arch
-- Linux's python-webencodings. html5lib needs it (Qt WebEngine's build
-- checks for html5lib).

metadata({
	name = "webencodings",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "A Python implementation of the WHATWG Encoding standard",
	website = "https://doc.courtbouillon.org/webencodings",
	git = "https://github.com/CourtBouillon/webencodings",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Simon Sapin and CourtBouillon",
		website = "https://github.com/CourtBouillon/webencodings",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "web", "encoding" },
	sources = {
		{
			url = "https://github.com/CourtBouillon/webencodings/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "webencodings-" .. version .. ".tar.gz",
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
					"zoi:@core/python/flit-core",
					"zoi:@core/python/installer",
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

local src = "webencodings-" .. version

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
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		(cd "$SRC" && PYTHONPATH="$site" python3 -P -m pytest -q -p no:cacheprovider --import-mode=importlib tests)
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
