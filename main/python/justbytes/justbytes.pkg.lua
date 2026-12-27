local version = ZOI.VERSION or "0.15.3"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- Upstream does not sign releases. This is GitHub's archive of the tag,
-- pinned by hash.
local sha512 =
	"238835efdfb44ea675a6cd780c12a9918ea3b2aca4ec2ae3f61d0c855a11318b6a6d826564754cbfaf1a730246644b852372ad23fcfefee42e6959a692c150b8"


metadata({
	name = "justbytes",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Computing with and displaying sizes in bytes",
	website = "https://github.com/mulkieran/justbytes",
	git = "https://github.com/mulkieran/justbytes",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Anne Mulhern",
		website = "https://github.com/mulkieran/justbytes",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library" },
	sources = {
		{
			url = "https://github.com/mulkieran/justbytes/archive/v" .. version .. ".tar.gz",
			name = "justbytes-" .. version .. ".tar.gz",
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
	-- What the tests import.
	test = {
		required = {
			"zoi:@main/python/justbases",
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@main/python/justbases",
		},
	},
})

local src = "justbytes-" .. version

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
		python3 -c 'import sys; from importlib.metadata import version; assert version("justbytes") == sys.argv[1]' "$VER"
		cd "$SRC"
		python3 -m unittest discover -t . -s tests/test_deterministic
	]=],
		{ SRC = src, VER = version }
	)
	return true
end
