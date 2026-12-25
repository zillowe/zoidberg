local version = ZOI.VERSION or "2.3.3.4"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha512sums. Upstream publishes no signature.
local sha512 =
	"1c9da9077edcebd46563bd9e47d330518e0b30061016650a759cfe051e9748fdad8932a472b1cca53a6adafed5f41656527271fc5f55ddfcefb558f0d83286b4"

-- The C++ port of Lucene behind LibreOffice's help search, as Arch Linux
-- builds it, with Arch's (mostly Fedora's) patches (patches/): the
-- pkg-config file fixed, the contribs library installed, zlib detection,
-- GCC atomics, warnings, debug output, narrowing conversions, multimap
-- insertion and a missing <time.h>. The bundled Boost and zlib are
-- deleted (the system's are used), multithreading on, Unicode (not ASCII)
-- mode, the contribs library built (LibreOffice uses its analyzers).
-- clucene-config.h is linked into the include directory, as Arch.
-- Upstream's test program needs test data the release tarball does not
-- ship (Arch runs no tests); a program built against the staged library
-- runs instead.
--
-- main: libclucene-core, libclucene-shared, libclucene-contribs-lib
-- dev:  the headers, clucene-config.h, .so links, pkg-config file and
--       CMake configuration

metadata({
	name = "clucene",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "C++ port of the Lucene text search engine",
	website = "https://clucene.sourceforge.net/",
	git = "https://git.code.sf.net/p/clucene/code",
	license = "Apache-2.0 OR LGPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The CLucene developers",
		website = "https://clucene.sourceforge.net/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libclucene-core.so", "libclucene-shared.so", "libclucene-contribs-lib.so" },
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
			libs = { "libclucene-core.so.1" },
			hints = { dnf = "clucene-core", pacman = "clucene", apt = "libclucene-core1v5" },
		},
	},
	tags = { "cpp", "library", "search", "indexing" },
	sources = {
		{
			url = {
				"https://downloads.sourceforge.net/clucene/clucene-core-" .. version .. ".tar.gz",
				"https://distfiles.gentoo.org/distfiles/10/clucene-core-" .. version .. ".tar.gz",
			},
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
					"zoi:@core/patch",
					"zoi:@core/zlib",
					"zoi:@main/boost:dev",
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
					"zoi:@core/zlib",
				},
			},
			dev = {
				required = {
					"zoi:@main/clucene",
				},
			},
		},
	},
})

local src = "clucene-core-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/CLucene",
	"usr/lib/libclucene-core.so",
	"usr/lib/libclucene-shared.so",
	"usr/lib/libclucene-contribs-lib.so",
	"usr/lib/pkgconfig",
}

function prepare()
	once.run("prepared", function()
		-- Arch Linux's patches, in its order and with its -p levels.
		sh.run(
			[[
			cd "$SRC"
			p="$PKGLUADIR/patches"
			patch -Np1 -i "$p/clucene-core-2.3.3.4-install_contribs_lib.patch"
			patch -Np1 -i "$p/clucene-core-2.3.3.4-pkgconfig.patch"
			patch -Np1 -i "$p/fix_zlib_detections.diff"
			patch -Np0 -i "$p/clucene-warnings.patch"
			patch -Np0 -i "$p/clucene-gcc-atomics.patch"
			patch -Np0 -i "$p/clucene-debug.patch"
			patch -Np0 -i "$p/clucene-narrowing-conversions.patch"
			patch -Np0 -i "$p/clucene-multimap-put.patch"
			patch -Np1 -i "$p/0001-Fix-missing-include-time.h.patch"
			rm -rf src/ext/boost src/ext/zlib
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DENABLE_ASCII_MODE=OFF",
			"-DENABLE_PACKAGING=OFF",
			"-DBUILD_CONTRIBS_LIB:BOOL=ON",
			"-DLIB_DESTINATION:PATH=/usr/lib",
			"-DLUCENE_SYS_INCLUDES:PATH=/usr/lib",
			"-DDISABLE_MULTITHREADING=OFF",
			"-DCMAKE_POLICY_VERSION_MINIMUM=3.5",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	-- As Arch Linux: the stray CMake directory goes, and clucene-config.h is
	-- reachable from the include directory.
	sh.run([[
		rm -r "$ROOT/usr/lib/CLuceneConfig.cmake"
		ln -s /usr/lib/CLucene/clucene-config.h "$ROOT/usr/include/CLucene/clucene-config.h"
	]])
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
	zlicense(src .. "/APACHE.license")
	zlicense(src .. "/LGPL.license")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- An index in memory: a document added, then found by a query
		-- (the build tree's headers, the staged libraries).
		main = [[
			cat > clucene-test.cpp <<'CPP'
#include <CLucene.h>
#include <cstdio>
using namespace lucene::analysis::standard;
using namespace lucene::document;
using namespace lucene::index;
using namespace lucene::queryParser;
using namespace lucene::search;
using namespace lucene::store;
int main()
{
    RAMDirectory dir;
    StandardAnalyzer analyzer;
    IndexWriter *w = _CLNEW IndexWriter(&dir, &analyzer, true);
    Document doc;
    doc.add(*_CLNEW Field(_T("text"), _T("hello office world"),
                          Field::STORE_YES | Field::INDEX_TOKENIZED));
    w->addDocument(&doc);
    w->close();
    _CLDELETE(w);
    IndexSearcher s(&dir);
    Query *q = QueryParser::parse(_T("office"), _T("text"), &analyzer);
    Hits *h = s.search(q);
    size_t n = h->length();
    std::printf("%zu\n", n);
    _CLDELETE(h);
    _CLDELETE(q);
    s.close();
    return n == 1 ? 0 : 1;
}
CPP
			g++ -I"$SRC/src/core" -I"$SRC/src/shared" -I"$PWD/build/src/shared" \
				clucene-test.cpp -o clucene-test \
				-L"$ROOT/usr/lib" -l:libclucene-core.so.1 -l:libclucene-shared.so.1
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./clucene-test
			rm -f clucene-test clucene-test.cpp
			test -e "$ROOT/usr/lib/libclucene-contribs-lib.so.1"
		]],
		dev = [[
			test -f "$ROOT/usr/include/CLucene.h"
			test -L "$ROOT/usr/include/CLucene/clucene-config.h"
			test -f "$ROOT/usr/lib/CLucene/clucene-config.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libclucene-core)" = "$VER"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
