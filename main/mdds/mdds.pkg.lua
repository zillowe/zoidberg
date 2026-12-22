local version = ZOI.VERSION or "3.2.1"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha256sums (Fedora and Alpine Linux are on other
-- releases). Upstream publishes no signature.
local sha256 = "673f5bb94612dbba581fc92b99b5e5dd1a53e29496a5dbc936432f6b0687c112"

-- Multi-dimensional data structures (flat segment tree, multi type vector,
-- R-tree, ...), a C++ header-only library. LibreOffice 26.8 needs the 3.x
-- API (mdds-3.0), as do libixion, liborcus and libetonyek. Built as Arch
-- Linux builds it (autogen.sh, then upstream's tests against Boost). One
-- package, as Arch: headers and the pkg-config file only.

metadata({
	name = "mdds",
	repo = "main",
	version = version,
	revision = "1",
	description = "Collection of multi-dimensional data structures and indexing algorithms (C++ headers)",
	website = "https://gitlab.com/mdds/mdds",
	git = "https://gitlab.com/mdds/mdds",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Kohei Yoshida",
		website = "https://gitlab.com/mdds/mdds",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		files = { "/usr/include/mdds-3.0/mdds/multi_type_vector.hpp" },
		hints = { dnf = "mdds-devel", pacman = "mdds", apt = "libmdds-dev" },
	},
	tags = { "cpp", "library", "header-only", "data-structures" },
	sources = {
		{
			url = "https://gitlab.com/api/v4/projects/mdds%2Fmdds/packages/generic/source/"
				.. version
				.. "/mdds-"
				.. version
				.. ".tar.xz",
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	test = {
		required = {
			-- Upstream's tests use Boost (Arch Linux's checkdepends).
			"zoi:@main/boost:dev",
		},
	},
})

local src = "mdds-" .. version

function build()
	once.run("built", function()
		-- As Arch Linux: autogen.sh regenerates and runs configure.
		sh.run([[cd "$SRC" && ./autogen.sh --prefix=/usr]], { SRC = src })
	end)
end

function package()
	autotools.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests (make check, as Arch Linux's check()), then a
	-- program built against the staged headers.
	sh.run(
		[[
		make -C "$SRC" -j"$(nproc)" check
		test "$(pkg-config --with-path="$ROOT/usr/share/pkgconfig" --modversion mdds-3.0)" = "$VER"
		cat > mdds-test.cpp <<'CPP'
#include <mdds/flat_segment_tree.hpp>
int main()
{
    mdds::flat_segment_tree<int, int> t(0, 100, 0);
    t.insert_front(10, 20, 5);
    int v = 0;
    t.search(15, v);
    return v == 5 ? 0 : 1;
}
CPP
		g++ -std=c++17 -I"$ROOT/usr/include/mdds-3.0" mdds-test.cpp -o mdds-test
		./mdds-test
		rm -f mdds-test mdds-test.cpp
	]],
		{ SRC = src, VER = version }
	)
	return true
end
