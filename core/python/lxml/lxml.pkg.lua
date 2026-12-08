local version = ZOI.VERSION or "6.2.1"
local sha512 = "601fe29253a428cc988374db5864d0b7bc7afc401fbf4a435f8f8a4e396b4ec3e779ecd21ffff912aa78b9efe6cd6a016552d5038ca22ecbd122ecf8d64209e3"
-- Upstream does not sign releases. The hash matches Gentoo's Manifest
-- for the same GitHub archive.
-- Built from the git tag, as Arch Linux and Gentoo do: Cython generates
-- the C sources.

metadata({
	name = "lxml",
	repo = "core/python",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Lxml",
	website = "https://lxml.de/",
	license = "BSD-3-Clause AND MIT AND MIT-CMU AND GPL-2.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The lxml developers",
		website = "https://lxml.de/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "xml", "html" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
					"zoi:@core/python/cython",
					"zoi:@core/libxml2",
					"zoi:@core/libxslt",
					"zoi:@core/gcc",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/libxml2",
			"zoi:@core/libxslt",
			"zoi:@core/glibc",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512, TOP = "lxml-lxml-" .. version } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://github.com/lxml/lxml/archive/lxml-$VER.tar.gz" \
			-o "lxml-$VER.tar.gz"
		echo "$SHA512  lxml-$VER.tar.gz" | sha512sum -c -
		tar -xf "lxml-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "$TOP"
		python -m build --wheel --no-isolation --skip-dependency-check
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "$TOP"
		python -m installer --destdir="$ROOT" dist/*.whl
	]],
		opts
	)
	zlicense("lxml-lxml-" .. version .. "/LICENSES.txt")
	zlicense("lxml-lxml-" .. version .. "/LICENSE.txt")
	zlicense("lxml-lxml-" .. version .. "/doc/licenses/BSD.txt")
	zlicense("lxml-lxml-" .. version .. "/doc/licenses/elementtree.txt")
	zlicense("lxml-lxml-" .. version .. "/doc/licenses/GPL.txt")
end

function test()
	cmd(
		[[
		ls "$ROOT"/usr/lib/python3*/site-packages/lxml-"$VER".dist-info/METADATA
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 -c "import lxml.etree"
	]],
		opts
	)
	return true
end
