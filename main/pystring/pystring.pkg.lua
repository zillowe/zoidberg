local version = ZOI.VERSION or "1.2.0"
local files = REQUIRE("files")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag, as Arch Linux downloads it; the
-- hash matches Arch Linux's PKGBUILD (sha512). Upstream signs nothing.
local sha512 =
	"0696553f63a2622280449b513dd9ccf92a8d7c05fad41dfa927f2bc1c3815e381348375278f7b58d932b49ea297e8b99f002c903adae49258a71120278304e84"

-- pystring, C++ functions with the interface and behaviour of Python's
-- string methods, as Arch Linux builds it: upstream's libtool Makefile,
-- libpystring.so.0 and the header in /usr/include/pystring (where
-- OpenColorIO, @main/opencolorio, looks for it). Upstream's unit test
-- (make test) runs in test().
--   main: libpystring
--   dev:  the header and .so link

metadata({
	name = "pystring",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "C++ functions matching the interface and behavior of python string methods with std::string",
	website = "https://github.com/imageworks/pystring",
	git = "https://github.com/imageworks/pystring",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Sony Pictures Imageworks",
		website = "https://github.com/imageworks",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libpystring.so" },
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
			libs = { "libpystring.so.0" },
			hints = { dnf = "pystring", pacman = "pystring", apt = "libpystring0" },
		},
	},
	tags = { "c++", "library", "string" },
	sources = {
		{
			url = "https://github.com/imageworks/pystring/archive/v" .. version .. ".tar.gz",
			name = "pystring-" .. version .. ".tar.gz",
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
					"zoi:@core/libtool",
					"zoi:@core/make",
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
			dev = {
				required = {
					"zoi:@main/pystring",
				},
			},
		},
	},
})

local src = "pystring-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libpystring.so",
}

function build()
	sh.run([[make -C "$SRC" CXXFLAGS="$CXXFLAGS"]], { SRC = src })
end

function package(args)
	local sub = (args and args.sub) or "main"

	sh.run(
		[[
		make -C "$SRC" DESTDIR="$ROOT" install
		rm -f "$ROOT"/usr/lib/*.la "$ROOT"/usr/lib/*.a
	]],
		{ SRC = src }
	)
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end
	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's unit test, then the staged library.
		main = [[
			make -C "$SRC" test
			test -e "$ROOT/usr/lib/libpystring.so.0"
			nm -DC "$ROOT/usr/lib/libpystring.so.0" | grep -q 'pystring::split'
		]],
		dev = [[
			test -f "$ROOT/usr/include/pystring/pystring.h"
			test -L "$ROOT/usr/lib/libpystring.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src })
	end
	return true
end
