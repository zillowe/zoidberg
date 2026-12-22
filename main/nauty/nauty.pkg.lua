local version = ZOI.VERSION or "2.9.3"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (nauty2_9_3.tar.gz); the hash matches
-- Fedora's sources file and Alpine Linux's sha512sums (SHA512). Upstream
-- signs nothing.
local sha512 =
	"a39a79d1697d3f603db69dea8b5c48c631d7517f44be1a4bb6ade4f5fcf0a61edaf5886230227bba69dd9a50f5db4439a33296fae58a3397321da64828aece9c"

-- nauty and Traces, Brendan McKay's and Adolfo Piperno's programs for
-- graph automorphism groups and canonical labelling, with gtools (geng,
-- directg, labelg, shortg and about a hundred more graph generators and
-- filters) and dreadnaut, as Arch Linux builds them: --enable-generic
-- (no -march=native; popcount and the like are detected at run time), the
-- headers in /usr/include/nauty. Shared libraries only (Arch Linux also
-- installs the static ones). COIN-OR's Cbc (@main/coin-or-cbc) uses it for
-- symmetry detection. Upstream's make check (runalltests) runs in test(),
-- as Alpine Linux's check() runs it.
--   main: the programs and the libnauty* libraries
--   dev:  the headers, .so links and pkg-config files

metadata({
	name = "nauty",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A program for computing automorphism groups of graphs and digraphs",
	website = "https://pallini.di.uniroma1.it/",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Brendan McKay and Adolfo Piperno",
		website = "https://pallini.di.uniroma1.it/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "dreadnaut", "geng", "genbg", "directg", "labelg", "shortg", "countg", "showg" },
		dev = {},
	},
	sub_provides = {
		main = { "libnauty.so" },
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
			commands = { "dreadnaut", "geng" },
			hints = { pacman = "nauty", apt = "nauty" },
		},
	},
	tags = { "c", "library", "cli", "graph-theory", "mathematics" },
	sources = {
		{
			url = "https://pallini.di.uniroma1.it/nauty" .. version:gsub("%.", "_") .. ".tar.gz",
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
					"zoi:@core/make",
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
					"zoi:@main/nauty",
				},
			},
		},
	},
})

local src = "nauty" .. version:gsub("%.", "_")
local dev_files = { "usr/include", "usr/lib/libnauty*[A-Z1].so", "usr/lib/libnauty.so", "usr/lib/pkgconfig" }

function build()
	once.run("built", function()
		-- As Arch Linux: LDFLAGS passed in CFLAGS, since upstream's
		-- makefile drops LDFLAGS.
		sh.run(
			[[
			cd "$SRC"
			export CFLAGS="${CFLAGS:-} ${LDFLAGS:-}"
			./configure --prefix=/usr --includedir=/usr/include/nauty \
				--enable-generic --disable-static
		]],
			{ SRC = src }
		)
		autotools.make(src, {})
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[rm -f "$ROOT"/usr/lib/*.la "$ROOT"/usr/lib/*.a]])
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYRIGHT")
	zlicense(src .. "/LICENSE-2.0.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests; then the staged geng counts the graphs on 5
		-- vertices (34) and the connected ones (21).
		main = [[
			(cd "$SRC" && chmod +x runalltests && PATH="$PWD:$PATH" LD_LIBRARY_PATH="$PWD/.libs" make check)
			test -e "$ROOT/usr/lib/libnauty-$VER.so"
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			test "$("$ROOT/usr/bin/geng" -u 5 2>&1 | sed -n 's/.*>Z \([0-9]*\) graphs.*/\1/p')" = 34
			test "$("$ROOT/usr/bin/geng" -cu 5 2>&1 | sed -n 's/.*>Z \([0-9]*\) graphs.*/\1/p')" = 21
			test -x "$ROOT/usr/bin/dreadnaut"
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/nauty/nauty.h"
			test -f "$ROOT/usr/include/nauty/gtools.h"
			test -L "$ROOT/usr/lib/libnauty.so"
			ls "$ROOT"/usr/lib/pkgconfig/*nauty*.pc >/dev/null
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
