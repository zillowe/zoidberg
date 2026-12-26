local version = ZOI.VERSION or "1.18.10"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha512sums; the release is also checked against its
-- signature.
local sha512 =
	"ab4bcf593f633b1ed16c0eb6aa4525458a00655ef9c87619bf85eaa966f8fd094a8e871b825f679e0d97923f8bbbf11841ff467022390ca2f1a5b5f66ccd5d1b"
-- David Robillard, who signs his releases (listed by Arch Linux).
local signing_keys = {
	"907D226E7E13FA337F014A083672782A9BF368F3",
}

-- As Arch Linux builds it, split as Arch Linux splits it:
--   main:             the LV2 headers, the specification bundles (Turtle data
--                     in /usr/lib/lv2) and the pkg-config file
--   example-plugins:  the example plugins (amp, fifths, metro, midigate,
--                     params); as Arch Linux, without the sampler and scope,
--                     which need GTK 2
--   docs:             the specification documentation, generated with
--                     lv2specgen (rdflib, lxml, Markdown, Pygments) and
--                     Doxygen [lv2-docs]
-- Not run: upstream's tests, which are code-quality checks (codespell,
-- black, flake8, pylint; Arch Linux ignores their failures). test() checks
-- the Turtle data with sord_validate instead.

metadata({
	name = "lv2",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "LV2 audio plugin standard: headers and specifications",
	website = "https://lv2plug.in/",
	git = "https://gitlab.com/lv2/lv2",
	license = "ISC",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "David Robillard, Steve Harris and the LV2 contributors",
		website = "https://lv2plug.in/",
	},
	-- main: the headers, specification bundles and pkg-config file
	-- example-plugins: the eg-*.lv2 example plugins
	-- docs: the HTML specification documentation
	sub_packages = { "main", "example-plugins", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		["example-plugins"] = {},
		docs = {},
	},
	sub_provides = {
		main = {},
		["example-plugins"] = {},
		docs = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			hints = { dnf = "lv2", pacman = "lv2", apt = "lv2-dev" },
		},
	},
	tags = {
		"c",
		"audio",
		"plugin",
		"lv2",
		"headers",
	},
	sources = {
		{
			url = "https://lv2plug.in/spec/lv2-" .. version .. ".tar.xz",
			sha512 = sha512,
			sig = ".sig",
			keys = signing_keys,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					-- the documentation, as Arch Linux
					"zoi:@core/asciidoc",
					"zoi:@core/doxygen",
					"zoi:@core/python",
					"zoi:@core/python/lxml",
					"zoi:@core/python/markdown",
					"zoi:@core/python/pygments",
					"zoi:@main/python/rdflib",
					"zoi:@main/serd",
					-- sord_validate, for test()
					"zoi:@main/sord",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				optional = {
					"zoi:@core/python/lxml: lv2specgen.py",
					"zoi:@core/python/markdown: lv2specgen.py",
					"zoi:@core/python/pygments: lv2specgen.py",
					"zoi:@main/python/rdflib: lv2specgen.py",
					"zoi:@main/sord: lv2_validate (sord_validate)",
				},
			},
			["example-plugins"] = {
				required = {
					"zoi:@core/glibc",
					"zoi:@main/lv2",
				},
			},
			docs = {},
		},
	},
})

local src = "lv2-" .. version
local example_files = { "usr/lib/lv2/eg-*" }
local docs_files = { "usr/share/doc/lv2" }

function prepare()
	once.run("prepared", function()
		-- As Arch Linux: the sampler and scope examples need GTK 2.
		sh.run(
			[[sed -i -e '/eg-sampler.lv2/d' -e '/eg-scope.lv2/d' "$SRC/plugins/meson.build"]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Ddocs=enabled",
			"-Dplugins=enabled",
			"-Dtests=disabled",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.remove(example_files)
		files.remove(docs_files)
	elseif sub == "example-plugins" then
		files.keep(example_files)
	elseif sub == "docs" then
		files.keep(docs_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The specifications' Turtle data is valid, by upstream's test
		-- (all of it at once: the files use each other's terms).
		main = [[
			test -f "$ROOT/usr/include/lv2/core/lv2.h"
			test -f "$ROOT/usr/lib/lv2/core.lv2/lv2core.ttl"
			find "$ROOT/usr/lib/lv2" -name '*.ttl' -exec sord_validate {} +
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion lv2)" = "$VER"
		]],
		["example-plugins"] = [[
			test -f "$ROOT/usr/lib/lv2/eg-amp.lv2/manifest.ttl"
			nm -D "$ROOT"/usr/lib/lv2/eg-amp.lv2/*.so | grep -q ' T lv2_descriptor$'
		]],
		docs = [[
			test -n "$(find "$ROOT/usr/share/doc/lv2" -name '*.html' -print -quit)"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
