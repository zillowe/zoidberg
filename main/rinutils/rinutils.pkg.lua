local version = ZOI.VERSION or "0.10.3"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Fedora's sources file and
-- Alpine Linux's APKBUILD (SHA512). Upstream does not sign releases.
local sha512 =
	"fe9e774c597012bb0d86b867bb05d27d00234edcca89a61f715f96464e06d5985286328b2cb8960f1582ea25fb5b04eb37b6384b3d178b8dca959f4e3d86a0ff"

-- rinutils, Shlomi Fish's header-only C utility macros, as Arch Linux
-- builds it: the headers, the pkg-config file and the CMake package that
-- @main/freecell-solver and @main/black-hole-solver build against. There
-- is no library, so everything is in main. Upstream's tests need Perl
-- modules that are not packaged (Test::Differences and others); test()
-- compiles a program against the staged headers.

metadata({
	name = "rinutils",
	repo = "main",
	version = version,
	revision = "1",
	description = "C11 / gnu11 utilities C library by Shlomi Fish",
	website = "https://github.com/shlomif/rinutils",
	git = "https://github.com/shlomif/rinutils",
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
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		files = { "/usr/include/rinutils/rinutils.h" },
		hints = { dnf = "rinutils-devel", pacman = "rinutils", apt = "librinutils-dev" },
	},
	tags = { "c", "library", "headers", "development" },
	sources = {
		{
			url = "https://github.com/shlomif/rinutils/releases/download/"
				.. version
				.. "/rinutils-"
				.. version
				.. ".tar.xz",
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
				},
			},
		},
	},
})

local src = "rinutils-" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build", { "-DWITH_TEST_SUITE=OFF" })
		cmake.build("build")
	end)
end

function package()
	cmake.install("build")
	zlicense(src .. "/LICENSE")
end

function test()
	-- A program using the staged headers.
	sh.run([[
		test -f "$ROOT/usr/include/rinutils/rinutils.h"
		test -f "$ROOT/usr/lib/pkgconfig/librinutils.pc"
		printf '#include <rinutils/rinutils.h>\nint main(void) { return 0; }\n' > t.c
		cc -std=gnu11 -I"$ROOT/usr/include" t.c -o t
		./t
		rm t t.c
	]])
	return true
end
