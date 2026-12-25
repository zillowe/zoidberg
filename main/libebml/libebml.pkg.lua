local version = ZOI.VERSION or "1.4.7"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The release tarball (dl.matroska.org); the hash matches Fedora's
-- sources file (sha512). (Arch Linux builds the git tag.)
local sha512 =
	"4fbcfb71862d6ea3f04931ad75c01f1e88d3d32f28c225dfee2e22fd4d72bdc109df9d1149708ede40cc80b419a6ab3ae32371d170c9118a5d5be49b628d5ee5"

-- libebml, the Extensible Binary Meta Language library Matroska is built
-- on, as Arch Linux builds it (shared, with CMake). libmatroska and VLC's
-- MKV demuxer use it.
-- Split into main (the library) and dev (headers, .so link, CMake
-- package and pkg-config file; Arch keeps them in the one package).

metadata({
	name = "libebml",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Extensible Binary Meta Language library",
	website = "https://www.matroska.org/",
	git = "https://github.com/Matroska-Org/libebml",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Steve Lhomme, Moritz Bunkus and the Matroska developers",
		website = "https://www.matroska.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libebml.so" },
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
			libs = { "libebml.so.5" },
			hints = { dnf = "libebml", pacman = "libebml", apt = "libebml5" },
		},
	},
	tags = { "c++", "library", "matroska", "multimedia" },
	sources = {
		{
			url = "https://dl.matroska.org/downloads/libebml/libebml-" .. version .. ".tar.xz",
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
					"zoi:@main/libebml",
				},
			},
		},
	},
})

local src = "libebml-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libebml.so",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", { "-DBUILD_SHARED_LIBS=ON", "-DCMAKE_POLICY_VERSION_MINIMUM=3.5" })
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

	zlicense(src .. "/LICENSE.LGPL")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged library reports its version and writes and reads back an
		-- EBML header.
		main = [==[
			cat > ebml-test.cc <<'EOF'
#include <ebml/EbmlVersion.h>
#include <ebml/EbmlHead.h>
#include <ebml/MemIOCallback.h>
#include <string>
using namespace libebml;
int main(int argc, char **argv) {
	if (EbmlCodeVersion != std::string(argv[1])) return 1;
	EbmlHead head;
	MemIOCallback out;
	head.Render(out, true);
	return out.GetDataBufferSize() > 0 ? 0 : 2;
}
EOF
			c++ -std=c++17 -o ebml-test ebml-test.cc -I"$SRC" -Ibuild -L"$ROOT/usr/lib" -l:libebml.so.5
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./ebml-test "$VER"
		]==],
		dev = [==[
			test -f "$ROOT/usr/include/ebml/EbmlHead.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libebml)" = "$VER"
			ls "$ROOT"/usr/lib/cmake/EBML/*.cmake >/dev/null
		]==],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
