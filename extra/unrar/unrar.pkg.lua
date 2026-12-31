local version = ZOI.VERSION or "7.3.3"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- RARLAB's source tarball (unrarsrc-<version>.tar.gz); the hash matches
-- Gentoo's Manifest (sha512; Arch Linux pins it by sha256). Upstream signs
-- nothing.
local sha512 =
	"989f3d1b3d199bc8055fd9a9aab9ce073d5de49fb08e067077b48fa543f25fbac1382264d68a6a74490d54bbcf41ef69ea740f7610d4a4dc4facadfeffdcb2e7"

-- In extra: the UnRAR licence allows the source and the binaries to be
-- freely distributed (Arch Linux, Debian's non-free and Gentoo ship them),
-- but forbids using the code to re-create the RAR compression algorithm,
-- so it is not free software.
--
-- As Arch Linux builds unrar and libunrar, with the distribution's compiler
-- flags in place of the makefile's (which hard-code -march=native). Split
-- as Arch Linux splits it (its package names in brackets):
--   main: the unrar program [unrar]
--   libs: libunrar.so, the library programs such as rar2fs load (upstream
--         gives it no soname) [libunrar]
--   dev:  dll.hpp, its header, in /usr/include/unrar [libunrar]

metadata({
	name = "unrar",
	repo = "extra",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "The RAR uncompression program and library",
	website = "https://www.rarlab.com/rar_add.htm",
	license = "UnRAR",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Alexander Roshal (RARLAB)",
		website = "https://www.rarlab.com/",
	},
	sub_packages = { "main", "libs", "dev" },
	-- libs was called lib before.
	sub_replaces = {
		libs = { "@extra/unrar:lib" },
	},
	main_subs = { "main" },
	sub_bins = {
		main = { "unrar" },
		libs = {},
		dev = {},
	},
	sub_provides = {
		main = {},
		libs = { "libunrar.so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	sub_compat = {
		main = {
			commands = { "unrar" },
			hints = { dnf = "unrar", pacman = "unrar", apt = "unrar" },
		},
	},
	tags = { "c++", "archive", "rar", "compression", "cli" },
	sources = {
		{
			url = "https://www.rarlab.com/rar/unrarsrc-" .. version .. ".tar.gz",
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
					"zoi:@core/sed",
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
				},
			},
			libs = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@extra/unrar:libs",
				},
			},
		},
	},
})

function prepare()
	once.run("prepared", function()
		-- As Arch Linux: the distribution's flags, not the makefile's.
		sh.run([[sed -e '/CXXFLAGS=/d' -e '/LDFLAGS=/d' -i unrar/makefile]])
	end)
end

function build()
	once.run("built", function()
		-- The library is built from a copy of the tree, since both builds
		-- leave their objects in it (as Arch Linux).
		sh.run([[
			rm -rf libunrar
			cp -a unrar libunrar
			export LDFLAGS="${LDFLAGS:-} -pthread"
			make -C libunrar lib
			make -C unrar -j1
		]])
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	if sub == "main" then
		sh.run([[install -Dm755 unrar/unrar -t "$ROOT/usr/bin"]])
		zlicense("unrar/license.txt")
	elseif sub == "libs" then
		sh.run([[install -Dm755 libunrar/libunrar.so -t "$ROOT/usr/lib"]])
		zlicense("libunrar/license.txt")
	else
		sh.run([[install -Dm644 libunrar/dll.hpp -t "$ROOT/usr/include/unrar"]])
		zlicense("libunrar/license.txt")
	end
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged program runs and prints its banner and usage (its
		-- version there is RAR's, 7.x, not the source release's), and
		-- rejects a file that is not a RAR archive.
		main = [[
			out="$("$ROOT/usr/bin/unrar" 2>&1 || true)"
			echo "$out" | grep -q '^UNRAR 7\.'
			echo "$out" | grep -q 'Extract files with full path'
			echo 'not a rar archive' > not.rar
			! "$ROOT/usr/bin/unrar" t not.rar
			rm not.rar
		]],
		libs = [[
			nm -D --defined-only "$ROOT/usr/lib/libunrar.so" | grep -q ' RAROpenArchiveEx$'
			nm -D --defined-only "$ROOT/usr/lib/libunrar.so" | grep -q ' RARProcessFile$'
		]],
		dev = [[
			test -f "$ROOT/usr/include/unrar/dll.hpp"
			grep -q 'RAR_DLL_VERSION' "$ROOT/usr/include/unrar/dll.hpp"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub])
	end
	return true
end
