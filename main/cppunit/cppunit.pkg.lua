local version = ZOI.VERSION or "1.15.1"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The release tarball (LibreOffice hosts CppUnit's releases); the hash
-- matches Fedora's sources file (SHA512; Arch Linux pins it by sha256).
-- Upstream signs nothing.
local sha512 =
	"0feb47faec451357bb4c4e287efa17bb60fd3ad966d5350e9f25b414aaab79e94921024b0c0497672f8d3eeb22a599213d2d71d9e1d28b243b3e37f3a9a43691"

-- CppUnit, the C++ port of JUnit, as Arch Linux builds it: the shared
-- library (linked --as-needed, Arch's libtool edit) and the DrawPlot test
-- runner, with upstream's tests. Doxygen finds nothing to build without
-- --enable-doxygen (Arch Linux's makedepends notwithstanding), so there is
-- no API reference. @main/taglib runs its tests with it.
--   main: libcppunit-1.15.so.1, DllPlugInTester
--   dev:  the headers, libcppunit.so, the pkg-config file and the aclocal
--         macro

metadata({
	name = "cppunit",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "C++ unit testing framework",
	website = "https://www.freedesktop.org/wiki/Software/cppunit/",
	git = "https://gerrit.libreoffice.org/cppunit",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Michael Feathers, Baptiste Lepilleur and the LibreOffice developers",
		website = "https://www.freedesktop.org/wiki/Software/cppunit/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "DllPlugInTester" },
		dev = {},
	},
	sub_provides = {
		main = { "libcppunit.so" },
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
			libs = { "libcppunit-1.15.so.1" },
			hints = { dnf = "cppunit", pacman = "cppunit", apt = "libcppunit-1.15-0" },
		},
	},
	tags = { "c++", "library", "testing" },
	sources = {
		{
			url = "https://dev-www.libreoffice.org/src/cppunit-" .. version .. ".tar.gz",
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
					"zoi:@core/pkgconf",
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
					"zoi:@main/cppunit",
				},
			},
		},
	},
})

local src = "cppunit-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libcppunit.so",
	"usr/lib/pkgconfig",
	"usr/share/aclocal",
}

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static" })
		-- Arch Linux's edit: link the library --as-needed.
		sh.run([[sed -i -e 's/ -shared / -Wl,-O1,--as-needed\0/g' "$SRC/libtool"]], { SRC = src })
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[
		find "$ROOT/usr/lib" -name '*.la' -delete
		rm -rf "$ROOT/usr/share/doc"
	]])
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
		-- Upstream's tests (Arch Linux's check()), then a test fixture run
		-- by the staged library's text runner.
		main = [[
			make -C "$SRC" check
			test -e "$ROOT/usr/lib/libcppunit-1.15.so.1"
			cat > t.cpp <<'EOF'
#include <cppunit/extensions/HelperMacros.h>
#include <cppunit/extensions/TestFactoryRegistry.h>
#include <cppunit/ui/text/TestRunner.h>
class T : public CppUnit::TestFixture {
	CPPUNIT_TEST_SUITE(T);
	CPPUNIT_TEST(twice);
	CPPUNIT_TEST_SUITE_END();
public:
	void twice() { CPPUNIT_ASSERT_EQUAL(42, 2 * 21); }
};
CPPUNIT_TEST_SUITE_REGISTRATION(T);
int main() {
	CppUnit::TextUi::TestRunner r;
	r.addTest(CppUnit::TestFactoryRegistry::getRegistry().makeTest());
	return r.run() ? 0 : 1;
}
EOF
			c++ t.cpp -o t -I"$SRC/include" -L"$ROOT/usr/lib" -l:libcppunit-1.15.so.1
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./t | grep -q 'OK (1)'
			rm t.cpp t
		]],
		dev = [[
			test -f "$ROOT/usr/include/cppunit/TestCase.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion cppunit)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
