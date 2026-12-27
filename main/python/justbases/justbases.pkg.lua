local version = ZOI.VERSION or "0.15.3"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- Upstream does not sign releases. This is GitHub's archive of the tag,
-- pinned by hash.
local sha512 =
	"2a670b3d503152ed53a889195bfb80c964b5dce258359f73d1b858d03247c8022def9eb6f6ddaaef6ebd0bdc94bf3a5b60226b85e7999e32e683affd51f5dad4"


metadata({
	name = "justbases",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Conversion of integers and rationals to any base",
	website = "https://github.com/mulkieran/justbases",
	git = "https://github.com/mulkieran/justbases",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Anne Mulhern",
		website = "https://github.com/mulkieran/justbases",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library" },
	sources = {
		{
			url = "https://github.com/mulkieran/justbases/archive/v" .. version .. ".tar.gz",
			name = "justbases-" .. version .. ".tar.gz",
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
					"zoi:@core/tar",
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

local src = "justbases-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests, without the ones using Hypothesis.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		export PYTHONPATH="$site" PYTHONDONTWRITEBYTECODE=1
		python3 -c 'import sys; from importlib.metadata import version; assert version("justbases") == sys.argv[1]' "$VER"
		cd "$SRC"
		python3 -m unittest discover -t . -s tests/test_deterministic
	]=],
		{ SRC = src, VER = version }
	)
	return true
end
