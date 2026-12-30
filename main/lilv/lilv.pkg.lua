local version = ZOI.VERSION or "0.28.0"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha512sums; the release is also checked against its
-- signature.
local sha512 =
	"754c9996670235766b84e416bbcb5352a7376e86f7fa373f9428125552294a5d6b032a363ea51fbbf81b88c8f2e47b3566a07bf0992e6e6ebd1bbf31651d9024"
-- David Robillard, who signs his releases (listed by Arch Linux).
local signing_keys = {
	"907D226E7E13FA337F014A083672782A9BF368F3",
}

-- As Arch Linux builds it (the library, the C++ wrapper header and the
-- tools, with the bash completion moved out of /etc), split as Arch Linux:
--   main:  liblilv-0.so.0
--   tools: lv2info, lv2ls, lv2apply, lv2bench and their manual pages and
--          bash completion
--   dev:   the headers, liblilv-0.so and pkg-config file
--   python: the Python bindings, for NumPy users (Arch's python-lilv)
--   docs:  the API documentation, built with Doxygen, sphinxygen and Sphinx
--          with the LV2 theme (Arch's lilv-docs)

metadata({
	name = "lilv",
	repo = "main",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "C library for hosting LV2 audio plugins",
	website = "https://drobilla.net/software/lilv.html",
	git = "https://gitlab.com/lv2/lilv",
	license = "ISC AND (0BSD OR ISC)",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "David Robillard",
		website = "https://drobilla.net/",
	},
	sub_packages = { "main", "tools", "dev", "python", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		tools = { "lv2apply", "lv2bench", "lv2info", "lv2ls" },
		dev = {},
		python = {},
		docs = {},
	},
	sub_provides = {
		main = { "liblilv-0.so" },
		tools = {},
		dev = {},
		python = {},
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
			libs = { "liblilv-0.so.0" },
			hints = { dnf = "lilv-libs", pacman = "lilv", apt = "liblilv-0-0" },
		},
		tools = {
			commands = { "lv2info", "lv2ls" },
			hints = { dnf = "lilv", pacman = "lilv-tools", apt = "lilv-utils" },
		},
		python = {
			hints = { dnf = "python3-lilv", pacman = "python-lilv", apt = "python3-lilv" },
		},
	},
	tags = {
		"c",
		"library",
		"audio",
		"plugin",
		"lv2",
	},
	sources = {
		{
			url = "https://download.drobilla.net/lilv-" .. version .. ".tar.xz",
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
					"zoi:@core/libsndfile:dev",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@main/lv2",
					"zoi:@main/serd:dev",
					"zoi:@main/sord:dev",
					"zoi:@main/sratom:dev",
					"zoi:@main/zix:dev",
					-- the Python bindings, and their tests
					"zoi:@core/python",
					"zoi:@main/python/numpy",
					-- the API documentation
					"zoi:@core/doxygen",
					"zoi:@core/python/sphinx",
					"zoi:@main/python/sphinx-lv2-theme",
					"zoi:@main/python/sphinxygen",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@main/lv2",
					"zoi:@main/serd",
					"zoi:@main/sord",
					"zoi:@main/sratom",
					"zoi:@main/zix",
				},
			},
			tools = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/libsndfile",
					"zoi:@main/lilv",
					"zoi:@main/serd",
					"zoi:@main/zix",
				},
			},
			dev = {
				required = {
					"zoi:@main/lilv",
					"zoi:@main/lv2",
					"zoi:@main/serd:dev",
					"zoi:@main/sord:dev",
					"zoi:@main/sratom:dev",
					"zoi:@main/zix:dev",
				},
			},
			python = {
				required = {
					"zoi:@core/python",
					"zoi:@main/lilv",
					"zoi:@main/python/numpy",
				},
			},
			docs = {},
		},
	},
})

local src = "lilv-" .. version
local tools_files = { "usr/bin", "usr/share/man/man1", "usr/share/bash-completion" }
local dev_files = { "usr/include", "usr/lib/liblilv-0.so", "usr/lib/pkgconfig" }
local python_files = { "usr/lib/python3*" }
local docs_files = { "usr/share/doc" }

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dbindings_cpp=enabled",
			"-Dbindings_py=enabled",
			"-Ddocs=enabled",
			"-Dhtml=enabled",
			"-Dsinglehtml=enabled",
			"-Dtools=enabled",
			"-Dtests=enabled",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	-- As Arch Linux: the bash completion where bash-completion loads it.
	sh.run([[
		install -Dm644 "$ROOT/etc/bash_completion.d/lilv" -t "$ROOT/usr/share/bash-completion/completions/"
		rm -r "$ROOT/etc"
	]])
	if sub == "main" then
		files.remove(tools_files)
		files.remove(dev_files)
		files.remove(python_files)
		files.remove(docs_files)
	elseif sub == "tools" then
		files.keep(tools_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "python" then
		files.keep(python_files)
	elseif sub == "docs" then
		-- As Arch Linux: without the version suffix and Sphinx's build
		-- info.
		files.keep(docs_files)
		sh.run([[
			mv "$ROOT/usr/share/doc/lilv-0" "$ROOT/usr/share/doc/lilv"
			find "$ROOT" -type f -iname '*.buildinfo' -delete
		]])
	end

	zlicense(src .. "/LICENSES/0BSD.txt")
	-- The ISC license: LICENSES/ISC.txt is a link to it.
	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (the Python bindings' too), as Arch Linux's
		-- check().
		main = [[
			meson test -C build --print-errorlogs
			test -e "$ROOT/usr/lib/liblilv-0.so.0"
		]],
		-- lv2ls lists the LV2 plugins in an empty path without failing.
		tools = [[
			mkdir -p empty-lv2
			LV2_PATH="$PWD/empty-lv2" LD_LIBRARY_PATH="$PWD/build" "$ROOT/usr/bin/lv2ls"
			rmdir empty-lv2
		]],
		dev = [[
			test -f "$ROOT/usr/include/lilv-0/lilv/lilv.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion lilv-0)" = "$VER"
		]],
		-- The staged module loads the just-built library and finds no
		-- plugins in an empty path.
		python = [[
			site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
			mkdir -p empty-lv2
			LV2_PATH="$PWD/empty-lv2" LD_LIBRARY_PATH="$PWD/build" PYTHONPATH="$site" python3 -c \
				"import lilv; w = lilv.World(); w.load_all(); assert len(w.get_all_plugins()) == 0"
			rmdir empty-lv2
		]],
		docs = [[
			find "$ROOT/usr/share/doc/lilv" -name index.html | grep -q .
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
