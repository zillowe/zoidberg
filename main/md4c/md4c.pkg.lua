local version = ZOI.VERSION or "0.6.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag; the hash matches Gentoo's Manifest
-- and Fedora's sources file (SHA512). Arch Linux builds the same tag from
-- git. Upstream signs nothing.
local sha512 =
	"a8b3deba8b6e25b11cfc8f796ff8299d47f73c0e668badeaadd38609d72d1d301c662e17f0fab6ccefe382d83bad6f47a3aedf68a16021521822cc7a285efcad"

-- As Arch Linux builds it: libmd4c, libmd4c-html and md2html. Qt 6
-- (QtGui's QTextDocument) parses Markdown with it.
--   main: the libraries and md2html
--   dev:  the headers, .so links, pkg-config and CMake files

metadata({
	name = "md4c",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "C Markdown parser",
	website = "https://github.com/mity/md4c",
	git = "https://github.com/mity/md4c",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Martin Mitáš",
		website = "https://github.com/mity/md4c",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "md2html" },
		dev = {},
	},
	sub_provides = {
		main = { "libmd4c.so", "libmd4c-html.so" },
		dev = {},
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
			libs = { "libmd4c.so.0", "libmd4c-html.so.0" },
			commands = { "md2html" },
			hints = { dnf = "md4c", pacman = "md4c", apt = "libmd4c0" },
		},
	},
	tags = { "c", "library", "markdown", "parser" },
	sources = {
		{
			url = "https://github.com/mity/md4c/archive/refs/tags/v" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cmake",
					"zoi:@core/gcc",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					-- upstream's test runner
					"zoi:@core/python",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@main/md4c",
				},
			},
		},
	},
})

local src = "md4c-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libmd4c.so",
	"usr/lib/libmd4c-html.so",
	"usr/lib/pkgconfig",
	"usr/lib/cmake",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/LICENSE.md")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's CommonMark specification tests with the built md2html,
		-- then the staged one.
		main = [[
			python3 "$SRC/test/run-testsuite.py" -s "$SRC/test/spec.txt" -p "$PWD/build/md2html/md2html"
			test -e "$ROOT/usr/lib/libmd4c.so.0"
			test -e "$ROOT/usr/lib/libmd4c-html.so.0"
			printf '# Title\n\n*text*\n' | LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/md2html" | grep -q '<h1>Title</h1>'
		]],
		dev = [[
			test -f "$ROOT/usr/include/md4c.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion md4c)" = "$VER"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" md4c-html
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
