local version = ZOI.VERSION or "2.0.0"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the tag; the hash is the sha512 in Arch Linux's
-- unittestpp PKGBUILD. Upstream signs nothing.
local sha512 =
	"39318f4ed31534c116679a3257bf1438a6c4b3bef1894dfd40aea934950c6c8197af6a7f61539b8e9ddc67327c9388d7e8a6f8a3e0e966ad26c07554e2429cab"

-- UnitTest++, a lightweight C++ unit testing framework, as Arch Linux's
-- unittestpp builds it: the static library (upstream builds no shared
-- one), the headers in /usr/include/UnitTest++, the CMake package and the
-- pkg-config file, with Arch's patch giving the pkg-config file its version
-- (patches/, the same sha512 as Arch's PKGBUILD) and -Werror dropped. The
-- build runs upstream's self-tests (TestUnitTest++) as Arch's does.
-- @main/enchant runs its test suite with it.

metadata({
	name = "unittest-cpp",
	repo = "main",
	version = version,
	revision = "1",
	description = "Lightweight unit testing framework for C++",
	website = "https://github.com/unittest-cpp/unittest-cpp",
	git = "https://github.com/unittest-cpp/unittest-cpp",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Noel Llopis, Charles Nicholson and the UnitTest++ contributors",
		website = "https://github.com/unittest-cpp/unittest-cpp",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		files = { "/usr/include/UnitTest++/UnitTest++.h" },
		hints = { dnf = "unittest-cpp-devel", pacman = "unittestpp", apt = "libunittest++-dev" },
	},
	tags = { "c++", "library", "testing" },
	sources = {
		{
			url = "https://github.com/unittest-cpp/unittest-cpp/archive/v" .. version .. "/unittest-cpp-" .. version .. ".tar.gz",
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
					"zoi:@core/make",
					"zoi:@core/patch",
				},
			},
		},
	},
})

local src = "unittest-cpp-" .. version

function prepare()
	-- Arch Linux's prepare().
	once.run("prepared", function()
		sh.run(
			[[
			patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/fix-pc-version.patch"
			sed -e 's/-Werror//' -i "$SRC/CMakeLists.txt"
		]],
			{ SRC = src }
		)
	end)
end

function build()
	-- Fat LTO objects, as Arch Linux: the library is static.
	once.run("built", function()
		sh.run(
			[[
			export CXXFLAGS="${CXXFLAGS:-} -ffat-lto-objects"
			cmake -S "$SRC" -B build \
				-DCMAKE_INSTALL_PREFIX=/usr \
				-DCMAKE_POLICY_VERSION_MINIMUM=3.5
			make -C build all
		]],
			{ SRC = src }
		)
	end)
end

function package()
	cmake.install("build")
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's self-tests again, then a test linked through the staged
	-- pkg-config file.
	sh.run(
		[[
		build/TestUnitTest++
		test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion UnitTest++)" = "$VER"
		cat > t.cpp <<'EOF'
#include <UnitTest++/UnitTest++.h>
TEST(Twice) { CHECK_EQUAL(42, 2 * 21); }
int main() { return UnitTest::RunAllTests(); }
EOF
		c++ t.cpp -o t -I"$ROOT/usr/include" "$ROOT"/usr/lib/libUnitTest++.a
		./t
		rm t.cpp t
	]],
		{ VER = version }
	)
	return true
end
