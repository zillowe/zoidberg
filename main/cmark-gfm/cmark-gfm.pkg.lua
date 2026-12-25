local version = ZOI.VERSION or "0.29.0.gfm.14"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag (upstream publishes no tarball of its
-- own and signs nothing). The hash is the sha256 Void Linux's template and
-- Homebrew's formula publish for this file (they agree); Arch Linux builds
-- the git tag and publishes only a hash of the checkout, Gentoo's sha512
-- is for 0.29.0.gfm.13. Nobody publishes a sha512 for this release.
local sha256 = "1c1acf50c5e9939e170b6e017ec06fcf94abeb383670b819d091a285b7ba11fe"

-- cmark-gfm, GitHub's fork of cmark with the GitHub Flavored Markdown
-- extensions (tables, strikethrough, autolinks, task lists, footnotes),
-- as Arch Linux builds it: shared libraries only, with Arch's footnote
-- label fix (patches/0001-fix-footnote-labels.patch) and upstream's tests
-- (spec and regression tests, which run Python). Vicinae renders Markdown
-- with it (USE_SYSTEM_CMARK_GFM). Upstream installs its CMake export files
-- in /usr/lib/cmake and /usr/lib/cmake-gfm-extensions, as Arch Linux
-- ships them (Terra moves the first with a patch; nothing here needs it).
--   main: the libraries and the cmark-gfm program
--   dev:  headers, .so links, the pkg-config file, the CMake export files
--         and the API manual page (man3)

metadata({
	name = "cmark-gfm",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "GitHub's fork of cmark, a CommonMark parsing and rendering library and program in C",
	website = "https://github.com/github/cmark-gfm",
	git = "https://github.com/github/cmark-gfm",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "John MacFarlane and GitHub",
		website = "https://github.com/github/cmark-gfm",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "cmark-gfm" },
		dev = {},
	},
	sub_provides = {
		main = { "libcmark-gfm.so", "libcmark-gfm-extensions.so" },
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
			libs = { "libcmark-gfm.so." .. version, "libcmark-gfm-extensions.so." .. version },
			hints = { pacman = "cmark-gfm" },
		},
	},
	tags = { "c", "library", "markdown", "commonmark", "gfm" },
	sources = {
		{
			url = "https://github.com/github/cmark-gfm/archive/refs/tags/" .. version .. ".tar.gz",
			name = "cmark-gfm-" .. version .. ".tar.gz",
			sha256 = sha256,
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
					"zoi:@core/patch",
					-- the spec tests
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
					"zoi:@main/cmark-gfm",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/python",
		},
	},
})

local src = "cmark-gfm-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/cmake-gfm-extensions",
	"usr/lib/pkgconfig",
	"usr/lib/libcmark-gfm.so",
	"usr/lib/libcmark-gfm-extensions.so",
	"usr/share/man/man3",
}

function prepare()
	once.run("prepared", function()
		sh.run(
			[[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/0001-fix-footnote-labels.patch"]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			-- As Arch Linux: no static libraries.
			"-DCMARK_STATIC=OFF",
			"-DCMARK_SHARED=ON",
			"-DCMARK_TESTS=ON",
			-- Python is there: fail rather than skip the spec tests.
			"-DSPEC_TESTS=ON",
		})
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

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's spec, extension and regression tests, then the staged
		-- program with a table and strikethrough (the GFM extensions).
		main = [[
			ctest --test-dir build --output-on-failure
			test -e "$ROOT/usr/lib/libcmark-gfm.so.$VER"
			test -e "$ROOT/usr/lib/libcmark-gfm-extensions.so.$VER"
			printf '| a |\n|---|\n| ~~b~~ |\n' \
				| LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/cmark-gfm" -e table -e strikethrough \
				| grep -q '<td><del>b</del></td>'
			test -f "$ROOT/usr/share/man/man1/cmark-gfm.1"
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/cmark-gfm.h"
			test -f "$ROOT/usr/include/cmark-gfm-core-extensions.h"
			test -L "$ROOT/usr/lib/libcmark-gfm.so"
			test -L "$ROOT/usr/lib/libcmark-gfm-extensions.so"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libcmark-gfm)" = "$VER"
			test -f "$ROOT/usr/lib/cmake/cmark-gfm.cmake"
			test -f "$ROOT/usr/lib/cmake-gfm-extensions/cmark-gfm-extensions.cmake"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
