local version = ZOI.VERSION or "1.0.2"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag; the hash matches Fedora's sources
-- file (sha512, python3-mallard-ducktype). Arch Linux checks the git tag's
-- signature; the archive itself is not signed.
local sha512 = "7491d5bb3a0f7aeae73a9ecffdda7aac1ae3a9ab4595c8704913858a12309c890c7036b9b427fae816a62b598886d51679169648b64602c268dbf3eddf18587e"

-- A parser for Ducktype, the lightweight syntax for Mallard help pages, as
-- Arch Linux's mallard-ducktype: the mallard.ducktype module and the ducktype
-- converter (Ducktype to Mallard XML). yelp-tools uses it.

metadata({
	name = "mallard-ducktype",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Parser for the lightweight Ducktype syntax for Mallard",
	website = "http://projectmallard.org",
	git = "https://github.com/projectmallard/mallard-ducktype",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Shaun McCance",
		website = "http://projectmallard.org",
	},
	bins = { "ducktype" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "documentation", "mallard", "parser" },
	sources = {
		{
			url = "https://github.com/projectmallard/mallard-ducktype/archive/"
				.. version
				.. "/mallard-ducktype-"
				.. version
				.. ".tar.gz",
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

local src = "mallard-ducktype-" .. version

function build()
	python.build(src, { skip_dependency_check = true })
end

function package()
	python.install(src)
	zlicense(src .. "/COPYING")
end

function test()
	-- The staged converter turns a Ducktype page into Mallard XML.
	sh.run([=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		w="$(mktemp -d "$PWD/ducktype-test.XXXXXX")"
		printf '= Zoi Page\n\nA paragraph.\n' > "$w/index.duck"
		PYTHONPATH="$site" python3 "$ROOT/usr/bin/ducktype" "$w/index.duck"
		grep -q '<title>Zoi Page</title>' "$w/index.page"
		grep -q 'xmlns="http://projectmallard.org/1.0/"' "$w/index.page"
		rm -rf "$w"
	]=])
	return true
end
