local version = ZOI.VERSION or "5.0"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNU's release tarball; the hash matches Fedora's sources file (SHA512).
-- Upstream signs it with Andrew Makhorin's key
-- (A2B56CCB42220C06481335BAD17BF2305981E818, listed by Arch Linux), a
-- DSA-1024 key bound with SHA-1 self-signatures that Zoi's verifier
-- rejects, so the pinned hash is the trust anchor.
local sha512 =
	"4e92195fa058c707146f2690f3a38b46c33add948c852f67659ca005a6aa980bbf97be96528b0f8391690facb880ac2126cd60198c6c175e7f3f06cca7e29f9d"

-- GLPK, the GNU Linear Programming Kit (LP and MIP solvers, the GMPL
-- modelling language and the glpsol command), as Arch Linux builds it:
-- exact arithmetic with GMP, and Arch's C23 fix (patches/). Arch Linux
-- regenerates the build system after it; the patch touches only C code, so
-- the shipped configure is used. Upstream bundles AMD, COLAMD, zlib and
-- MiniSat and has no option to use system copies (Fedora patches them out;
-- Arch Linux keeps them). COIN-OR's CoinUtils (@main/coin-or-coinutils)
-- reads GMPL models with it. Upstream's make check solves its example
-- models with glpsol.
--   main: libglpk and glpsol
--   dev:  glpk.h and the .so link
--   docs: the reference manual and the GMPL language manual (PDF), as Arch
--         Linux installs them

metadata({
	name = "glpk",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "GNU Linear Programming Kit: solve LP, MIP and other problems",
	website = "https://www.gnu.org/software/glpk/glpk.html",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Andrew Makhorin",
		website = "https://www.gnu.org/software/glpk/",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "glpsol" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libglpk.so" },
		dev = {},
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
			libs = { "libglpk.so.40" },
			hints = { dnf = "glpk", pacman = "glpk", apt = "libglpk40" },
		},
	},
	tags = { "c", "library", "cli", "optimization", "linear-programming", "gnu" },
	sources = {
		{
			url = {
				"https://ftpmirror.gnu.org/gnu/glpk/glpk-" .. version .. ".tar.gz",
				"https://mirrors.kernel.org/gnu/glpk/glpk-" .. version .. ".tar.gz",
				"https://ftp.gnu.org/gnu/glpk/glpk-" .. version .. ".tar.gz",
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
					"zoi:@core/gcc",
					"zoi:@core/gmp",
					"zoi:@core/make",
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
					"zoi:@core/gmp",
				},
			},
			dev = {
				required = {
					"zoi:@main/glpk",
				},
			},
			docs = {},
		},
	},
})

local src = "glpk-" .. version
local dev_files = { "usr/include", "usr/lib/libglpk.so" }

function prepare()
	once.run("prepared", function()
		sh.run([[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/0001-fix-build-with-c23.patch"]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static", "--with-gmp" })
		autotools.as_needed(src)
		autotools.make(src, {})
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	if sub == "docs" then
		sh.run(
			[[install -Dm644 "$SRC/doc/glpk.pdf" "$SRC/doc/gmpl.pdf" -t "$ROOT/usr/share/doc/glpk"]],
			{ SRC = src }
		)
	else
		autotools.install(src)
		files.remove({ "usr/lib/*.la" })
		if sub == "main" then
			files.remove(dev_files)
		elseif sub == "dev" then
			files.keep(dev_files)
		end
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests; then the staged glpsol solves a small LP
		-- (optimum 2 at x = 2, y = 0).
		main = [[
			make -C "$SRC" check
			test -e "$ROOT/usr/lib/libglpk.so.40"
			readelf -d "$ROOT/usr/lib/libglpk.so.40" | grep -q 'libgmp'
			w="$(mktemp -d "$PWD/glpk-test.XXXXXX")"
			printf 'var x >= 0;\nvar y >= 0;\nmaximize z: x + y;\ns.t. c1: x + 2*y <= 2;\ns.t. c2: 2*x + y <= 4;\nend;\n' > "$w/t.mod"
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/glpsol" --math "$w/t.mod" -o "$w/t.out"
			grep -q 'Status:     OPTIMAL' "$w/t.out"
			grep -q 'Objective:  z = 2 (MAXimum)' "$w/t.out"
			rm -rf "$w"
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/glpk.h"
			grep -q "GLP_MAJOR_VERSION" "$ROOT/usr/include/glpk.h"
			test -L "$ROOT/usr/lib/libglpk.so"
		]],
		docs = [[
			test -s "$ROOT/usr/share/doc/glpk/glpk.pdf"
			test -s "$ROOT/usr/share/doc/glpk/gmpl.pdf"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src })
	end
	return true
end
