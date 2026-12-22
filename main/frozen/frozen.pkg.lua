local version = ZOI.VERSION or "1.2.0"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the tag, pinned by Fedora's sources file (sha512).
-- Upstream publishes no signature.
local sha512 =
	"644b29f60458fc5193a3fb16a347c190f9694d1bdbc75202aafe8d43eb72ce0433bbeaeb692f8ca485000d68b451ddc0236a1880ebbd64477f73198043d046b3"

-- Header-only constexpr containers (a compile-time alternative to gperf),
-- which LibreOffice uses for its static lookup tables. Arch Linux has no
-- package (its LibreOffice bundles this same 1.2.0); built as Fedora
-- builds it: CMake, upstream's tests (ctest). LibreOffice builds against
-- this one (--with-system-frozen). One package: headers and the CMake
-- package files.

metadata({
	name = "frozen",
	repo = "main",
	version = version,
	revision = "1",
	description = "Header-only constexpr alternative to gperf for C++14",
	website = "https://github.com/serge-sans-paille/frozen",
	git = "https://github.com/serge-sans-paille/frozen",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Serge Guelton",
		website = "https://github.com/serge-sans-paille/frozen",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		files = { "/usr/include/frozen/unordered_map.h" },
		hints = { dnf = "frozen-devel", apt = "libfrozen-dev" },
	},
	tags = { "cpp", "library", "header-only", "constexpr" },
	sources = {
		{
			url = "https://github.com/serge-sans-paille/frozen/archive/" .. version .. "/frozen-" .. version .. ".tar.gz",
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

local src = "frozen-" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build", { "-Dfrozen.tests=ON" })
		cmake.build("build")
	end)
end

function package()
	cmake.install("build")
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests (ctest, as Fedora's %check), then a constexpr map
	-- built against the staged headers.
	cmake.test("build")
	sh.run([[
		cat > frozen-test.cpp <<'CPP'
#include <frozen/string.h>
#include <frozen/unordered_map.h>
constexpr frozen::unordered_map<frozen::string, int, 2> m = {{"a", 1}, {"b", 2}};
static_assert(m.at("b") == 2, "lookup");
int main() { return m.at("a") == 1 ? 0 : 1; }
CPP
		g++ -std=c++17 -I"$ROOT/usr/include" frozen-test.cpp -o frozen-test
		./frozen-test
		rm -f frozen-test frozen-test.cpp
		test -d "$ROOT/usr/share/cmake/frozen"
	]])
	return true
end
