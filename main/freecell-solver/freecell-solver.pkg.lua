local version = ZOI.VERSION or "6.16.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Fedora's sources file and
-- Alpine Linux's APKBUILD (SHA512). Upstream does not sign releases.
local sha512 =
	"6c19faa9ebd1880aacaf7dcdf9d43fb5917ec601f83385ec7bd84df2f020c2ae1fe260846cc1b8e652d9efad5ef7c970be0aab24f1d6ffe53dcd0a39b7b86dcb"

-- Freecell Solver, the solver for Freecell and similar solitaire games
-- KPatience uses, as Arch Linux builds it (shared library only, without
-- upstream's test suite). The build generates code with Perl (Moo,
-- Path::Tiny, the Template Toolkit) and gperf, its sample boards with
-- Python (pysol_cards, six), and the man pages with Asciidoctor.
-- test() solves one of the generated boards with the staged program.
--   main: the library, the fc-solve programs and scripts, the presets
--   dev:  headers, the .so link and the pkg-config file

metadata({
	name = "freecell-solver",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A program that automatically solves layouts of Freecell and similar variants of Card Solitaire",
	website = "https://fc-solve.shlomifish.org",
	git = "https://github.com/shlomif/fc-solve",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Shlomi Fish",
		website = "https://www.shlomifish.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {
			"dbm-fc-solver",
			"depth-dbm-fc-solver",
			"fc-solve",
			"fc_solve_find_index_s2ints.py",
			"find-freecell-deal-index.py",
			"freecell-solver-fc-pro-range-solve",
			"freecell-solver-multi-thread-solve",
			"freecell-solver-range-parallel-solve",
			"gen-multiple-pysol-layouts",
			"make_pysol_freecell_board.py",
			"pi-make-microsoft-freecell-board",
			"transpose-freecell-board.py",
		},
		dev = {},
	},
	sub_provides = {
		main = { "libfreecell-solver.so" },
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
			libs = { "libfreecell-solver.so.0" },
			hints = { dnf = "freecell-solver", pacman = "freecell-solver", apt = "libfreecell-solver0" },
		},
	},
	tags = { "c", "library", "game", "cards", "solver" },
	sources = {
		{
			url = {
				"https://fc-solve.shlomifish.org/downloads/fc-solve/freecell-solver-" .. version .. ".tar.xz",
				-- Fedora's copy: upstream's server gives CI another file.
				"https://src.fedoraproject.org/repo/pkgs/rpms/freecell-solver/freecell-solver-"
					.. version
					.. ".tar.xz/sha512/"
					.. sha512
					.. "/freecell-solver-"
					.. version
					.. ".tar.xz",
			},
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/asciidoctor",
					"zoi:@core/cmake",
					"zoi:@core/gcc",
					"zoi:@core/gperf",
					"zoi:@core/ninja",
					"zoi:@core/perl",
					"zoi:@core/perl/moo",
					"zoi:@core/python",
					"zoi:@core/python/six",
					"zoi:@main/perl/path-tiny",
					"zoi:@main/perl/template-toolkit",
					"zoi:@main/python/pysol-cards",
					"zoi:@main/rinutils",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/glibc",
				},
				optional = {
					"zoi:@main/python/pysol-cards: the Python board generators",
				},
			},
			dev = {
				required = {
					"zoi:@main/freecell-solver",
				},
			},
		},
	},
})

local src = "freecell-solver-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/pkgconfig",
	"usr/lib/libfreecell-solver.so",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			-- As Arch Linux.
			"-DFCS_WITH_TEST_SUITE=OFF",
			"-DBUILD_STATIC_LIBRARY=OFF",
		})
		-- pod2man is in Perl's script directory, which only login shells have
		-- on PATH.
		sh.run([[
			export PATH="$PATH:/usr/bin/core_perl"
			cmake --build build -j"$(nproc)"
			# Microsoft FreeCell's deal 24, for test().
			cmake --build build --target 24.board
		]])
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

	zlicense(src .. "/COPYING.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Microsoft FreeCell's deal 24 (a board the build generated),
		-- solved by the staged program and library.
		main = [[
			test -e "$ROOT/usr/lib/libfreecell-solver.so.0"
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/fc-solve" build/24.board \
				| grep -q 'This game is solveable'
			test -f "$ROOT/usr/share/freecell-solver/presetrc"
			test -f "$ROOT/usr/share/man/man6/fc-solve.6"
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/freecell-solver/fcs_user.h"
			test -L "$ROOT/usr/lib/libfreecell-solver.so"
			test -f "$ROOT/usr/lib/pkgconfig/libfreecell-solver.pc"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
