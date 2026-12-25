local version = ZOI.VERSION or "2.0.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (GitHub release asset); the hash matches Arch
-- Linux's PKGBUILD (SHA512). Upstream signs it with the key Arch Linux
-- lists, but that key's user IDs are bound with SHA-1 signatures only,
-- which Zoi does not accept: the hash stands in.
local sha512 =
	"9ed2395ea2bd2a9d1520bc5641cb3223d545949c487576087cc4a180e8059f3bab86529c9b2199f05ffe26aac91415e5dd3b6c73bbf48ae88b61c7cd0bc73728"

-- par2cmdline, the PAR 2.0 parity file tool (verification and repair), as
-- Arch Linux builds it: CMake, with assertions kept (PAR2_KEEP_ASSERTS),
-- the par2create/par2verify/par2repair aliases and the manual page, and
-- upstream's tests run in test() (as Arch Linux's check()). One
-- difference: Arch Linux builds against its system cxxopts, which is not
-- packaged, so the header-only copy upstream ships is used. bup
-- (@main/bup) protects its backups with it. Split as Alpine Linux:
--   main: par2 and its aliases, the manual page
--   dev:  the static libpar2 and libpar2cli, headers and CMake package

metadata({
	name = "par2cmdline",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A PAR 2.0 compatible file verification and repair tool",
	website = "https://github.com/Parchive/par2cmdline",
	git = "https://github.com/Parchive/par2cmdline",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Peter B Clements, Ike Devolder and the Parchive contributors",
		website = "https://parchive.github.io/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "par2", "par2create", "par2verify", "par2repair" },
		dev = {},
	},
	sub_provides = {
		main = {},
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
			commands = { "par2" },
			hints = { dnf = "par2cmdline", pacman = "par2cmdline", apt = "par2" },
		},
	},
	tags = { "c++", "tools", "parity", "repair", "backup" },
	sources = {
		{
			url = "https://github.com/Parchive/par2cmdline/releases/download/v"
				.. version
				.. "/par2cmdline-"
				.. version
				.. ".tar.gz",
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
					"zoi:@main/par2cmdline",
				},
			},
		},
	},
})

local src = "par2cmdline-" .. version
local dev_files = {
	"usr/include",
	"usr/lib",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", { "-DPAR2_KEEP_ASSERTS=ON" })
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
		-- Upstream's tests (as Arch Linux's check()), then the staged tool
		-- repairs a damaged file from its parity files.
		main = [[
			ctest --test-dir build --output-on-failure -j"$(nproc)"
			rm -rf par2-test && mkdir par2-test && cd par2-test
			head -c 65536 /dev/urandom > data.bin
			cp data.bin data.orig
			"$ROOT/usr/bin/par2" create -q -r10 data.par2 data.bin
			printf 'damaged' | dd of=data.bin bs=1 seek=1000 conv=notrunc 2>/dev/null
			! "$ROOT/usr/bin/par2verify" -q data.par2
			"$ROOT/usr/bin/par2repair" -q data.par2
			cmp data.bin data.orig
			test -L "$ROOT/usr/bin/par2create" || test -f "$ROOT/usr/bin/par2create"
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/par2/version.h"
			ls "$ROOT"/usr/lib/*par2*.a >/dev/null
			test -f "$ROOT/usr/lib/cmake/par2/par2-config.cmake"
		]],
	}
	sh.run(checks[sub])
	return true
end
