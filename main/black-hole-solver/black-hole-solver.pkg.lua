local version = ZOI.VERSION or "1.14.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Fedora's sources file and
-- Alpine Linux's APKBUILD (SHA512). Upstream does not sign releases.
local sha512 =
	"53bf292e4c78916a95645c2821fe6fce0305873268356eb4c3c3ee0e18c0df650bca79fb7a71ab30ab206c0da07b846a47b45745391d7c43ba8cbc849d041053"

-- Black Hole Solver, the solver for the Golf, Black Hole and All in a Row
-- solitaire games KPatience uses, as Arch Linux builds it (shared library
-- only). The build generates code with Perl (Path::Tiny) and Python.
-- Upstream's tests need Perl test modules that are not packaged
-- (Test::Differences, Test::Trap and others); test() checks the staged
-- program and library.
--   main: the library and the black-hole-solve program
--   dev:  headers, the .so link and the pkg-config file

metadata({
	name = "black-hole-solver",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Solvers and statistics for 'Golf' solitaire, 'Black Hole' solitaire, 'All in a Row' solitaire and related card patience games",
	website = "https://www.shlomifish.org/open-source/projects/black-hole-solitaire-solver/",
	git = "https://github.com/shlomif/black-hole-solitaire",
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
		main = { "black-hole-solve" },
		dev = {},
	},
	sub_provides = {
		main = { "libblack_hole_solver.so" },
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
			libs = { "libblack_hole_solver.so.1" },
			hints = { dnf = "black-hole-solver", pacman = "black-hole-solver", apt = "libblack-hole-solver1" },
		},
	},
	tags = { "c", "library", "game", "cards", "solver" },
	sources = {
		{
			url = {
				"https://fc-solve.shlomifish.org/downloads/fc-solve/black-hole-solver-"
					.. version
					.. ".tar.xz",
				-- Fedora's copy: upstream's server gives CI another file.
				"https://src.fedoraproject.org/repo/pkgs/rpms/black-hole-solver/black-hole-solver-"
					.. version
					.. ".tar.xz/sha512/"
					.. sha512
					.. "/black-hole-solver-"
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
					"zoi:@core/cmake",
					"zoi:@core/gcc",
					"zoi:@core/ninja",
					"zoi:@core/perl",
					"zoi:@core/python",
					"zoi:@main/perl/path-tiny",
					"zoi:@main/rinutils",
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
					"zoi:@main/black-hole-solver",
				},
			},
		},
	},
})

local src = "black-hole-solver-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/pkgconfig",
	"usr/lib/libblack_hole_solver.so",
}

function build()
	once.run("built", function()
		-- As Arch Linux: no static library.
		cmake.configure(src, "build", { "-DBUILD_STATIC_LIBRARY=OFF" })
		-- pod2man is in Perl's script directory, which only login shells have
		-- on PATH.
		sh.run([[
			export PATH="$PATH:/usr/bin/core_perl"
			cmake --build build -j"$(nproc)"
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

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			test -e "$ROOT/usr/lib/libblack_hole_solver.so.1"
			test -x "$ROOT/usr/bin/black-hole-solve"
			readelf -d "$ROOT/usr/bin/black-hole-solve" | grep -q 'libblack_hole_solver'
			nm -D "$ROOT/usr/lib/libblack_hole_solver.so.1" | grep -q ' T black_hole_solver_create'
			test -f "$ROOT/usr/share/man/man6/black-hole-solve.6"
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/black-hole-solver/black_hole_solver.h"
			test -L "$ROOT/usr/lib/libblack_hole_solver.so"
			test -f "$ROOT/usr/lib/pkgconfig/libblack-hole-solver.pc"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
