local version = ZOI.VERSION or "1.9.8"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream does not sign releases. This is the GitHub archive of the tag;
-- the hash matches Arch Linux's PKGBUILD and Gentoo's Manifest.
local sha512 =
	"849957d9c87edc1d375698a9ea2709b7304cabc2b05ba180dc09f68653e32316e1ae4fe0108ab63ec7b56d255ccbc6ccf8715cf8396c1438edda775bec74b05b"

-- As Arch Linux builds jsoncpp (shared and static libraries) and its
-- check(): meson's tests and upstream's JSON and unit test runners, and the
-- API documentation (Doxygen with Graphviz's dot, made by upstream's
-- doxybuild.py) in the docs sub-package, as Arch Linux's jsoncpp-doc.
metadata({
	name = "jsoncpp",
	repo = "core",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "C++ library for interacting with JSON",
	website = "https://github.com/open-source-parsers/jsoncpp",
	git = "https://github.com/open-source-parsers/jsoncpp",
	license = "MIT OR LicenseRef-Public-Domain",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The JsonCpp authors",
		website = "https://github.com/open-source-parsers/jsoncpp",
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
			libs = { "libjsoncpp.so.27" },
			hints = { pacman = "jsoncpp" },
		},
	},
	sub_packages = { "main", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		docs = {},
	},
	sub_provides = {
		main = { "libjsoncpp.so" },
		docs = {},
	},
	tags = { "cpp", "library", "json" },
	sources = {
		{
			url = "https://github.com/open-source-parsers/jsoncpp/archive/" .. version .. "/jsoncpp-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/doxygen",
					"zoi:@core/gcc",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/python",
					"zoi:@main/graphviz",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
				},
			},
			docs = {},
		},
	},
})

local src = "jsoncpp-" .. version

function prepare()
	-- As Arch Linux: the tag archive lacks the version file meson reads.
	once.run("prepared", function()
		sh.run([[echo "$VER" > "$SRC/version"]], { SRC = src, VER = version })
	end)
end

function build()
	-- The shared and the static library, as Arch Linux builds them.
	once.run("built", function()
		meson.setup(src, "build", { "--default-library=shared" })
		meson.compile("build")
		meson.setup(src, "build-static", { "--default-library=static" })
		meson.compile("build-static")
		-- The API documentation, as Arch Linux makes it.
		sh.run([[cd "$SRC" && python3 doxybuild.py --doxygen="$(command -v doxygen)" --with-dot]], { SRC = src })
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	if sub == "docs" then
		-- As Arch Linux's jsoncpp-doc.
		sh.run(
			[[
			install -d "$ROOT/usr/share/doc/jsoncpp"
			cp -a "$SRC/dist/doxygen/jsoncpp-api-html-$VER" "$ROOT/usr/share/doc/jsoncpp/html"
		]],
			{ SRC = src, VER = version }
		)
		zlicense(src .. "/LICENSE")
		return
	end
	meson.install("build")
	meson.install("build-static")
	-- Broken CMake config, removed as Arch Linux does:
	-- https://github.com/open-source-parsers/jsoncpp/issues/1568
	sh.run([[rm -r "$ROOT/usr/lib/cmake"]])
	zdoc(src .. "/README.md")
	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "docs" then
		sh.run([[
			test -s "$ROOT/usr/share/doc/jsoncpp/html/index.html"
			# Graphviz's graphs (and their legend).
			find "$ROOT/usr/share/doc/jsoncpp/html" -name '*__incl.*' -o -name 'graph_legend*' -o -name '*inherit__graph*' | grep -q .
		]])
		return true
	end
	-- Arch Linux's check: meson's tests, then upstream's JSON test vectors
	-- and unit tests through its Python runners. Then the staged headers
	-- and libraries.
	meson.test("build")
	sh.run(
		[[
		cd "$SRC/test"
		python3 runjsontests.py "$OLDPWD/build/jsontestrunner"
		python3 rununittests.py "$OLDPWD/build/jsoncpp_test"
		test -f "$ROOT/usr/include/json/json.h"
		test -e "$ROOT/usr/lib/libjsoncpp.so"
		test -f "$ROOT/usr/lib/libjsoncpp.a"
		test -f "$ROOT/usr/lib/pkgconfig/jsoncpp.pc"
	]],
		{ SRC = src }
	)
	return true
end
