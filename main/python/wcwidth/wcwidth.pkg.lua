local version = ZOI.VERSION or "0.9.7"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- Upstream does not sign releases. This is GitHub's archive of the tag,
-- pinned by hash.
local sha512 =
	"15aee32f4b9908ffb68f93f37a17e6432b5c461f1dc77dc1b8b9ce73e0f09fbcc695a5886325520230373d7987785c066c470b33c5e867faf230e7bc72140752"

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
