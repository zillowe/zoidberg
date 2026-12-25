local version = ZOI.VERSION or "0.20.0"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha256sums (Fedora has moved to 0.21, which
-- liborcus 0.21 and LibreOffice 26.8 do not use). Upstream publishes no
-- signature.
local sha256 = "8466a05f19f60b7568641a449704666308848f7bcaf8335f92ee9474a451e4cd"
-- The ABI in the library's name (libixion-0.20), as the release series.
local api = version:match("^(%d+%.%d+)")

-- The formula parser and interpreter of liborcus and LibreOffice Calc's
-- import filters, as Arch Linux builds it: upstream's boost.m4 update
-- (patches/, commit bfe5ab6a, for Boost.System being header-only), the
-- build system regenerated, mdds 3 and spdlog, the Python module and the
-- ixion-* tools, upstream's tests (make -k check, as Arch).
--
-- main:   libixion and the ixion-parser, ixion-sorter and
--         ixion-formula-tokenizer tools
-- dev:    the headers, .so link and pkg-config file
-- python: the ixion Python module

metadata({
	name = "libixion",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "General purpose formula parser and interpreter",
	website = "https://gitlab.com/ixion/ixion",
	git = "https://gitlab.com/ixion/ixion",
	license = "MPL-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Kohei Yoshida",
		website = "https://gitlab.com/ixion/ixion",
	},
	sub_packages = { "main", "dev", "python" },
	main_subs = { "main" },
	sub_bins = {
		main = { "ixion-formula-tokenizer", "ixion-parser", "ixion-sorter" },
		dev = {},
		python = {},
	},
	sub_provides = {
		main = { "libixion-" .. api .. ".so" },
		dev = {},
		python = {},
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
			libs = { "libixion-" .. api .. ".so.0" },
			commands = { "ixion-parser" },
			hints = { dnf = "libixion", pacman = "libixion", apt = "libixion-0.17-0" },
		},
	},
	tags = { "cpp", "library", "spreadsheet", "formula" },
	sources = {
		{
			url = "https://gitlab.com/api/v4/projects/ixion%2Fixion/packages/generic/source/"
				.. version
				.. "/libixion-"
				.. version
				.. ".tar.xz",
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/gcc",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/spdlog",
					"zoi:@main/boost:dev",
					"zoi:@main/mdds",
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
					"zoi:@main/boost",
				},
			},
			dev = {
				required = {
					"zoi:@main/libixion",
					-- The public headers include mdds's.
					"zoi:@main/mdds",
				},
			},
			python = {
				required = {
					"zoi:@core/python",
					"zoi:@main/libixion",
				},
			},
		},
	},
})

local src = "libixion-" .. version
local dev_files = { "usr/include", "usr/lib/libixion-" .. api .. ".so", "usr/lib/pkgconfig" }
local python_files = { "usr/lib/python3*" }

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			patch -Np1 -i "$PKGLUADIR/patches/bfe5ab6adadda265d575fec9c192e6f53f2ef9f5.patch"
			autoreconf -fiv
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static" })
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[find "$ROOT/usr/lib" -name '*.la' -delete]])
	if sub == "main" then
		files.remove(dev_files)
		files.remove(python_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "python" then
		files.keep(python_files)
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (make -k check, as Arch Linux's check()), then
		-- the staged tools loading the library.
		main = [[
			make -C "$SRC" -k check
			test -e "$ROOT/usr/lib/libixion-$API.so.0"
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			"$ROOT/usr/bin/ixion-parser" --help | grep -q -i usage
			"$ROOT/usr/bin/ixion-sorter" --help | grep -q -i usage
		]],
		dev = [[
			test -f "$ROOT/usr/include/libixion-$API/ixion/model_context.hpp"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion "libixion-$API")" = "$VER"
		]],
		python = [[
			sp="$(ls -d "$ROOT"/usr/lib/python3*/site-packages)"
			PYTHONPATH="$sp" LD_LIBRARY_PATH="$SRC/src/libixion/.libs" python3 -c 'import ixion; d = ixion.Document(); print(d)'
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version, API = api })
	return true
end
