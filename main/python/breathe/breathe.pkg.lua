local version = ZOI.VERSION or "5.1.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- Upstream publishes no signature. The hash matches Arch Linux's sha512sums
-- for GitHub's archive of the tag (the PyPI sdist lacks the parser
-- generator: the archive has it, as Arch builds).
local sha512 =
	"d5c6a94b6a9b6071192ba0a31478245a96ea9f0bfbeeac4ae43817425f31ab1874bf106768d1ebb48911fb9ea3ce00b8a492ae3150159a12889a0486a91c1024"

-- As Arch Linux's python-breathe: the bridge from Doxygen's XML output to
-- Sphinx (WirePlumber's documentation uses it). As Arch, the Doxygen XML
-- parser module is generated from its schema (`make parser`) before the
-- wheel is built with flit-core; Arch's extra `ruff format` of it is
-- cosmetic and skipped. Upstream's tests compare rendered Doxygen
-- examples (Arch deselects several); test() loads the extension in Sphinx.

metadata({
	name = "breathe",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Sphinx Doxygen renderer",
	website = "https://www.breathe-doc.org/",
	git = "https://github.com/breathe-doc/breathe",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Michael Jones and the Breathe contributors",
		website = "https://github.com/breathe-doc",
	},
	bins = { "breathe-apidoc" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "breathe-apidoc" },
		hints = {
			dnf = "python3-breathe",
			pacman = "python-breathe",
			apt = "python3-breathe",
		},
	},
	tags = { "python", "documentation", "sphinx", "doxygen" },
	sources = {
		{
			url = "https://github.com/breathe-doc/breathe/archive/v" .. version .. "/breathe-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/make",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/flit-core",
					"zoi:@core/python/installer",
					"zoi:@core/python/jinja2",
					-- the parser generator's script imports it
					"zoi:@core/python/setuptools",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/python/docutils",
			"zoi:@core/python/pygments",
			"zoi:@core/python/sphinx",
		},
	},
	-- What the package imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@core/python/docutils",
			"zoi:@core/python/pygments",
			"zoi:@core/python/sphinx",
		},
	},
})

local src = "breathe-" .. version

function build()
	-- The generated Doxygen XML parser (breathe/_parser.py), as Arch Linux.
	sh.run([[cd "$SRC" && make parser]], { SRC = src })
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The generated parser, and a one-page Sphinx project that loads the
	-- extension.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 -c 'import sys, breathe, breathe._parser; assert breathe.__version__ == sys.argv[1]' "$VER"
		t="$(mktemp -d)"
		printf 'project = "zoi"\nextensions = ["breathe"]\n' > "$t/conf.py"
		printf 'Probe\n=====\n\nHello.\n' > "$t/index.rst"
		PYTHONPATH="$site" python3 -m sphinx -q -b html "$t" "$t/html"
		grep -q Hello "$t/html/index.html"
		rm -r "$t"
	]=],
		{ VER = version }
	)
	return true
end
