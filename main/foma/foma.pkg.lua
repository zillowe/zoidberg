local version = ZOI.VERSION or "0.10.0+git20240712"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The git snapshot Alpine Linux builds (its 0.10.0_git20240712; Debian
-- packages the same snapshot as 0.10.0+s311.20240712). Upstream publishes
-- no release tarballs and signs nothing; Arch Linux has no foma package.
-- GitHub's archive of the commit; the hash matches Alpine Linux's APKBUILD
-- (SHA512).
local commit = "a2d32b383de9b7c312171a8e31443a7ff5aa741d"
local sha512 =
	"dcd8af139916dea7f6b92d78ca89606437df93880a80c219ac17f1862f547458eafdef4540214db431454d4ac77f733d15e513cfe38e67cf31ecc84539713f3f"

-- Foma, a finite-state compiler and C library (xfst/lexc compatible). It
-- compiles the Finnish morphology of @main/voikko-fi, the dictionary of
-- @main/libvoikko. Built with CMake as Alpine Linux builds it, shared only
-- (the static library is deleted, as Alpine; foma's own tools link it
-- statically, as upstream builds them). Split as Alpine Linux:
--   main: the foma, flookup and cgflookup tools and libfoma
--   dev:  the headers, the .so link and the pkg-config file

metadata({
	name = "foma",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Finite-state compiler and C library",
	website = "https://fomafst.github.io/",
	git = "https://github.com/mhulden/foma",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Mans Hulden",
		website = "https://fomafst.github.io/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "foma", "flookup", "cgflookup" },
		dev = {},
	},
	sub_provides = {
		main = { "libfoma.so" },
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
			libs = { "libfoma.so.0" },
			commands = { "foma", "flookup" },
			hints = { dnf = "foma", apt = "foma" },
		},
	},
	tags = { "c", "library", "linguistics", "finite-state", "compiler" },
	sources = {
		{
			url = "https://github.com/mhulden/foma/archive/" .. commit .. ".tar.gz",
			name = "foma-" .. commit .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bison",
					"zoi:@core/cmake",
					"zoi:@core/flex",
					"zoi:@core/gcc",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/readline",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/readline",
					"zoi:@core/zlib",
				},
			},
			dev = {
				required = {
					"zoi:@main/foma",
				},
			},
		},
	},
})

local src = "foma-" .. commit .. "/foma"
local dev_files = {
	"usr/include",
	"usr/lib/libfoma.so",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		-- CMake 4 no longer takes the 3.0 its CMakeLists.txt asks for.
		cmake.configure(src, "build", { "-DCMAKE_POLICY_VERSION_MINIMUM=3.5" })
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	files.remove({ "usr/lib/libfoma.a" })
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense("foma-" .. commit .. "/foma/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged compiler builds a small network, the staged lookup
		-- tool applies it: a word in it maps to itself, one outside it to
		-- "+?".
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			test -e "$ROOT/usr/lib/libfoma.so.0"
			"$ROOT/usr/bin/foma" -e 'regex {cat} | {dog};' -e 'save stack zoi.foma' -s
			test -s zoi.foma
			test "$(echo cat | "$ROOT/usr/bin/flookup" zoi.foma)" = "$(printf 'cat\tcat')"
			test "$(echo cow | "$ROOT/usr/bin/flookup" zoi.foma)" = "$(printf 'cow\t+?')"
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/fomalib.h"
			test -L "$ROOT/usr/lib/libfoma.so"
			pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --exists libfoma
		]],
	}
	sh.run(checks[sub])
	return true
end
