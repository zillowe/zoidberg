local version = ZOI.VERSION or "0.9.6"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- Upstream does not sign releases. This is GitHub's archive of the tag,
-- pinned by hash.
local sha512 =
	"19f49735d0b98ce0a29f4b55e14a7d9464ba4038fc85685937401c41ebef854e24dbc3eb7e8fa0507f649238edc7c720be18c70f523e223b7dcdd21dc75ce321"

-- Built with its C module, which setup.py skips with only a warning when it
-- cannot be compiled: test() checks that it is there.

metadata({
	name = "wcwidth",
	repo = "main/python",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Measures the displayed width of Unicode strings in a terminal",
	website = "https://github.com/jquast/wcwidth",
	git = "https://github.com/jquast/wcwidth",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jeff Quast",
		website = "https://github.com/jquast/wcwidth",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library" },
	sources = {
		{
			url = "https://github.com/jquast/wcwidth/archive/" .. version .. ".tar.gz",
			name = "wcwidth-" .. version .. ".tar.gz",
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
			"zoi:@core/glibc",
			"zoi:@core/python",
		},
	},
})

local src = "wcwidth-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- Widths, and the C module.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		export PYTHONPATH="$site" PYTHONDONTWRITEBYTECODE=1
		python3 -c 'import sys; from importlib.metadata import version; assert version("wcwidth") == sys.argv[1]' "$VER"
		python3 - <<'PY'
from wcwidth import wcswidth, wcwidth
from wcwidth import _wcwidth_c
assert wcwidth('a') == 1 and wcwidth('コ') == 2
assert wcswidth('コンニチハ') == 10
PY
	]=],
		{ SRC = src, VER = version }
	)
	return true
end
