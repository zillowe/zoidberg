local version = ZOI.VERSION or "0.21.0"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha256sums (Fedora has moved to 0.22, which
-- LibreOffice 26.8 does not use: it needs liborcus-0.21). Upstream
-- publishes no signature.
local sha256 = "1c6e473d6b8a63d61d0e6874a1762d6f0e0e78338d763e48ac93126ecde19b37"
-- The ABI in the libraries' names (liborcus-0.21), as the release series.
local api = version:match("^(%d+%.%d+)")

-- The spreadsheet import filters of LibreOffice Calc (xlsx, ods,
-- gnumeric, xls-xml, csv) and their parsers (XML, JSON, YAML, CSS), as
-- Arch Linux builds it: the build system regenerated, libixion as the
-- formula engine and spreadsheet model, the Python module, the orcus-*
-- tools, upstream's tests.
--
-- main:   the four liborcus libraries and the orcus-* tools
-- dev:    the headers, .so links and pkg-config files
-- python: the orcus Python package (Arch ships it in liborcus)

metadata({
	name = "liborcus",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "File import filter library for spreadsheet documents",
	website = "https://gitlab.com/orcus/orcus",
	git = "https://gitlab.com/orcus/orcus",
	license = "MPL-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Kohei Yoshida",
		website = "https://gitlab.com/orcus/orcus",
	},
	sub_packages = { "main", "dev", "python" },
	main_subs = { "main" },
	sub_bins = {
		main = {
			"orcus-css-dump",
			"orcus-csv",
			"orcus-detect",
			"orcus-gnumeric",
			"orcus-json",
			"orcus-mso-encryption",
			"orcus-ods",
			"orcus-styles-ods",
			"orcus-xls-xml",
			"orcus-xlsx",
			"orcus-xml",
			"orcus-yaml",
			"orcus-zip-dump",
		},
		dev = {},
		python = {},
	},
	sub_provides = {
		main = {
			"liborcus-" .. api .. ".so",
			"liborcus-mso-" .. api .. ".so",
			"liborcus-parser-" .. api .. ".so",
			"liborcus-spreadsheet-model-" .. api .. ".so",
		},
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
			libs = { "liborcus-" .. api .. ".so.0" },
			commands = { "orcus-csv" },
			hints = { dnf = "liborcus", pacman = "liborcus", apt = "liborcus-0.18-0" },
		},
	},
	tags = { "cpp", "library", "spreadsheet", "office" },
	sources = {
		{
			url = "https://gitlab.com/api/v4/projects/orcus%2Forcus/packages/generic/source/"
				.. version
				.. "/liborcus-"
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
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/zlib",
					"zoi:@main/boost:dev",
					"zoi:@main/libixion:dev",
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
					"zoi:@core/zlib",
					"zoi:@main/boost",
					"zoi:@main/libixion",
				},
			},
			dev = {
				required = {
					"zoi:@main/libixion:dev",
					"zoi:@main/liborcus",
					"zoi:@main/mdds",
				},
			},
			python = {
				required = {
					"zoi:@core/python",
					"zoi:@main/liborcus",
				},
				optional = {
					"zoi:@core/python/requests: the bugzilla tool (orcus.tools.bugzilla)",
				},
			},
		},
	},
})

local src = "liborcus-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/liborcus-" .. api .. ".so",
	"usr/lib/liborcus-mso-" .. api .. ".so",
	"usr/lib/liborcus-parser-" .. api .. ".so",
	"usr/lib/liborcus-spreadsheet-model-" .. api .. ".so",
	"usr/lib/pkgconfig",
}
local python_files = { "usr/lib/python3*" }

function prepare()
	once.run("prepared", function()
		sh.run([[cd "$SRC" && autoreconf -fiv]], { SRC = src })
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
		-- Upstream's tests (make check, as Arch Linux's check()), then the
		-- staged orcus-csv reading a CSV file into its spreadsheet model.
		main = [[
			make -C "$SRC" check
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			printf 'a,b\n1,2\n' > orcus-test.csv
			"$ROOT/usr/bin/orcus-csv" -f csv -o orcus-test.out orcus-test.csv
			grep -rq 'a' orcus-test.out
			rm -rf orcus-test.csv orcus-test.out
		]],
		dev = [[
			test -f "$ROOT/usr/include/liborcus-$API/orcus/orcus_xlsx.hpp"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion "liborcus-$API")" = "$VER"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion "liborcus-spreadsheet-model-$API")" = "$VER"
		]],
		python = [[
			sp="$(ls -d "$ROOT"/usr/lib/python3*/site-packages)"
			libs="$SRC/src/liborcus/.libs:$SRC/src/parser/.libs:$SRC/src/mso/.libs:$SRC/src/spreadsheet/.libs"
			PYTHONPATH="$sp" LD_LIBRARY_PATH="$libs" python3 -c 'import orcus.csv, orcus.xlsx, _orcus_json'
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version, API = api })
	return true
end
