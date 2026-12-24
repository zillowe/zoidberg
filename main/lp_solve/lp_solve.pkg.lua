local version = ZOI.VERSION or "5.5.2.14"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha256sums (Fedora builds a repackaged tarball).
-- Upstream publishes no signature.
local sha256 = "a4bbdc881128bdbe920a38e134c9add5db47f9aa814a0a018ba940b0f3c278c3"

-- The Mixed Integer Linear Programming solver behind LibreOffice Calc's
-- linear solver, built as Arch Linux builds its lpsolve: Fedora's patch
-- making upstream's ccc build scripts respect CC, CFLAGS and LDFLAGS
-- (patches/), the shared library (the static one deleted, as Arch) and
-- the lp_solve command, the headers in /usr/include/lpsolve. Upstream has
-- no test suite: the staged solver solves a small model instead.
--
-- main: liblpsolve55.so (no versioned soname upstream) and lp_solve
-- dev:  the headers

metadata({
	name = "lp_solve",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Mixed Integer Linear Programming (MILP) solver",
	website = "https://lpsolve.sourceforge.net/",
	git = "https://github.com/lp-solve/lp_solve",
	license = "LGPL-2.1-or-later AND (GPL-2.0-or-later WITH Bison-exception-2.2) AND BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Michel Berkelaar, Kjell Eikland and Peter Notebaert",
		website = "https://lpsolve.sourceforge.net/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "lp_solve" },
		dev = {},
	},
	sub_provides = {
		main = { "liblpsolve55.so" },
		dev = {},
	},
	-- Arch Linux's name for it.
	provides = { "lpsolve" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "liblpsolve55.so" },
			commands = { "lp_solve" },
			hints = { dnf = "lpsolve", pacman = "lpsolve", apt = "lp-solve" },
		},
	},
	tags = { "c", "cli", "library", "math", "optimization" },
	sources = {
		{
			url = "https://github.com/lp-solve/lp_solve/releases/download/"
				.. version
				.. "/lp_solve_"
				.. version
				.. "_source.tar.gz",
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/patch",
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
					"zoi:@main/lp_solve",
				},
			},
		},
	},
})

-- The release tarball unpacks into lp_solve (as in Arch Linux's PKGBUILD).
local src = "lp_solve"

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			patch -Np1 -i "$PKGLUADIR/patches/lp_solve-5.5.2.14-Respect-CC-CFLAGS-and-LDFLAGS.patch"
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		-- As Arch Linux: the library (only the shared one kept), then the
		-- command linked against it.
		sh.run(
			[[
			cd "$SRC/lpsolve55"
			sh -x ccc
			rm bin/ux*/liblpsolve55.a
			cd ../lp_solve
			sh -x ccc
		]],
			{ SRC = src }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"
	sh.run(
		[[
		cd "$SRC"
		if [ "$SUB" = main ]; then
			install -Dm755 lp_solve/bin/ux*/lp_solve -t "$ROOT/usr/bin/"
			install -Dm755 lpsolve55/bin/ux*/liblpsolve55.so -t "$ROOT/usr/lib/"
		else
			install -Dm644 lp*.h -t "$ROOT/usr/include/lpsolve/"
		fi
	]],
		{ SRC = src, SUB = sub }
	)
	zlicense(src .. "/README.txt")
	-- COLAMD's licence is in its header.
	zlicense(src .. "/colamd/colamd.h", "colamd.h")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged solver: maximize 3x + 2y subject to x + y <= 4,
		-- x + 3y <= 6, x <= 3 (optimum 11, at x = 3, y = 1).
		main = [[
			printf 'max: 3x + 2y;\nc1: x + y <= 4;\nc2: x + 3y <= 6;\nx <= 3;\n' > lp-test.lp
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/lp_solve" -S3 lp-test.lp > lp-test.out
			cat lp-test.out
			grep -Eq 'Value of objective function: +11(\.0+)?$' lp-test.out
			rm lp-test.lp lp-test.out
		]],
		dev = [[
			test -f "$ROOT/usr/include/lpsolve/lp_lib.h"
		]],
	}
	sh.run(checks[sub])
	return true
end
