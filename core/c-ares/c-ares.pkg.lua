local version = ZOI.VERSION or "1.34.9"
local cmake = REQUIRE("cmake")
local sh = REQUIRE("sh")
-- The release tarball (Arch Linux builds the signed git tag). The hash is
-- Alpine Linux's (c-ares 1.34.9 APKBUILD sha512sums).
local sha512 =
	"f4be5818d14cec48e96cc66d3f7dea3de60e3ae3d990972cf2e055140ad995a3bbf38f2a6ffd5c671f04b5f105f28ef022af721477a2d126be0803355c7c297a"
-- Release signing keys, as Arch Linux's validpgpkeys: Brad House (who signs
-- the 1.34 releases) and Daniel Stenberg.
local signing_keys = {
	"DA7D64E4C82C6294CB73A20E22E3D13B5411B7CA",
	"27EDEAF22F3ABCEB50DB9A125CC908FDB71E12C2",
}

-- As Arch Linux builds it: the shared library and the adig and ahost tools.
-- Unlike Arch Linux, upstream's tests are built against @core/gtest and run
-- as Alpine Linux runs them (without the live DNS tests, which need the
-- network); they are not installed.

metadata({
	name = "c-ares",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "A C library for asynchronous DNS requests",
	website = "https://c-ares.org/",
	git = "https://github.com/c-ares/c-ares",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Daniel Stenberg, Brad House and the c-ares contributors",
		website = "https://c-ares.org/",
	},
	bins = { "adig", "ahost" },
	provides = { "libcares.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		libs = { "libcares.so.2" },
		hints = { dnf = "c-ares", pacman = "c-ares" },
		-- Where the host lacks it, Zoi (1.31+) installs only its libraries,
		-- privately (lib/zoi-private), for the programs that need them.
		private = true,
	},
	tags = { "c", "library", "dns", "networking" },
	sources = {
		{
			url = "https://github.com/c-ares/c-ares/releases/download/v" .. version .. "/c-ares-" .. version .. ".tar.gz",
			sha512 = sha512,
			sig = ".asc",
			keys = signing_keys,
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
					-- upstream's tests (GoogleTest and GoogleMock)
					"zoi:@core/gtest:dev",
					"zoi:@core/ninja",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
	},
})

local src = "c-ares-" .. version

function build()
	-- Arch Linux's options (upstream's defaults: shared library, tools,
	-- threads), plus the tests.
	cmake.configure(src, "build", {
		"-DCARES_SHARED=ON",
		"-DCARES_STATIC=OFF",
		"-DCARES_BUILD_TOOLS=ON",
		"-DCARES_BUILD_TESTS=ON",
		"-DCARES_THREADS=ON",
		"-Wno-dev",
	})
	cmake.build("build")
end

function package()
	cmake.install("build")
	zlicense(src .. "/LICENSE.md")
	zdoc(src .. "/README.md")
	zdoc(src .. "/RELEASE-NOTES.md")
end

function test()
	-- Upstream's tests as Alpine Linux runs them (the Live ones need the
	-- network), then the staged library's version and a lookup of a numeric
	-- address (no network needed).
	sh.run(
		[[
		build/bin/arestest --gtest_filter=-*.Live*
		test -f "$ROOT/usr/lib/pkgconfig/libcares.pc"
		test -f "$ROOT/usr/share/man/man3/ares_init_options.3"
		w="$(mktemp -d "$PWD/c-ares-test.XXXXXX")"
		cd "$w"
		cat > t.c <<'C'
#include <stdio.h>
#include <ares.h>
int main(void)
{
	if (ares_library_init(ARES_LIB_INIT_ALL) != ARES_SUCCESS)
		return 1;
	puts(ares_version(NULL));
	ares_library_cleanup();
	return 0;
}
C
		gcc -I"$ROOT/usr/include" t.c -o t -L"$ROOT/usr/lib" -lcares
		test "$(LD_LIBRARY_PATH="$ROOT/usr/lib" ./t)" = "$VER"
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/ahost" 127.0.0.1 | grep -q 127.0.0.1
		cd - >/dev/null
		rm -rf "$w"
	]],
		{ VER = version }
	)
	return true
end
