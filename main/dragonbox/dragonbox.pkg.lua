local version = ZOI.VERSION or "1.1.3"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the tag, pinned by Fedora's sources file (sha512).
-- Upstream publishes no signature.
local sha512 =
	"41ac356ebced3312c0f9ea0f07ff372337ab78af69071f63f63dc12bd2b0088d5d89aae3792276599dd0393bfdfd2b979946c43d36042e43105080bcdcbe089d"

-- Dragonbox, the shortest round-trip float-to-string algorithm, as a
-- header-only C++ library: LibreOffice's number formatting uses it. Arch
-- Linux has no package (its LibreOffice bundles this same 1.1.3); built
-- as Fedora builds it: the header only (DRAGONBOX_INSTALL_TO_CHARS off),
-- installed where upstream puts it, /usr/include/dragonbox-<version>,
-- which is where LibreOffice's configure looks (--with-system-dragonbox).
-- Upstream's tests fetch Google Test and other projects at configure
-- time, so they are not built; a program printing doubles with the
-- staged header checks it instead. One package.

metadata({
	name = "dragonbox",
	repo = "main",
	version = version,
	revision = "1",
	description = "Reference implementation of the Dragonbox float-to-string algorithm (C++ header)",
	website = "https://github.com/jk-jeon/dragonbox",
	git = "https://github.com/jk-jeon/dragonbox",
	license = "Apache-2.0 WITH LLVM-exception OR BSL-1.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Junekey Jeon",
		website = "https://github.com/jk-jeon/dragonbox",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		files = { "/usr/include/dragonbox-" .. version .. "/dragonbox/dragonbox.h" },
		hints = { dnf = "dragonbox-devel" },
	},
	tags = { "cpp", "library", "header-only", "floating-point" },
	sources = {
		{
			url = "https://github.com/jk-jeon/dragonbox/archive/" .. version .. "/dragonbox-" .. version .. ".tar.gz",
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
})

local src = "dragonbox-" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build", { "-DDRAGONBOX_INSTALL_TO_CHARS=OFF" })
		cmake.build("build")
	end)
end

function package()
	cmake.install("build")
	zlicense(src .. "/LICENSE-Apache2-LLVM")
	zlicense(src .. "/LICENSE-Boost")
end

function test()
	-- The staged header: shortest decimal representations of two doubles.
	sh.run(
		[[
		cat > dragonbox-test.cpp <<'CPP'
#include <dragonbox/dragonbox.h>
int main()
{
    auto a = jkj::dragonbox::to_decimal(0.1);
    auto b = jkj::dragonbox::to_decimal(1234.5);
    return (a.significand == 1 && a.exponent == -1 &&
            b.significand == 12345 && b.exponent == -1) ? 0 : 1;
}
CPP
		g++ -std=c++17 -I"$ROOT/usr/include/dragonbox-$VER" dragonbox-test.cpp -o dragonbox-test
		./dragonbox-test
		rm -f dragonbox-test dragonbox-test.cpp
		test -d "$ROOT/usr/lib/cmake/dragonbox-$VER"
	]],
		{ VER = version }
	)
	return true
end
