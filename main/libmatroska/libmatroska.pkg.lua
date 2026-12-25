local version = ZOI.VERSION or "1.7.2"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The release tarball (dl.matroska.org); the hash matches Fedora's
-- sources file (sha512). (Arch Linux builds the git tag.)
local sha512 =
	"86b21a0ff3e5149a2824a9f21f9460179d02aecf477f2b9f1f92ce2f991033bd0cb209d81a4aeee2c0c5ffc193dac57a84dd4f529939b12c900f2cfb881618fb"

-- libmatroska, the Matroska (MKV/WebM) container library on libebml, as
-- Arch Linux builds it (shared, with CMake). VLC's MKV demuxer uses it
-- (@main/vlc:plugin-matroska).
-- Split into main (the library) and dev (headers, .so link, CMake
-- package and pkg-config file; Arch keeps them in the one package).

metadata({
	name = "libmatroska",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Matroska library",
	website = "https://www.matroska.org/",
	git = "https://github.com/Matroska-Org/libmatroska",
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
		main = { "libmatroska.so" },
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
			libs = { "libmatroska.so.7" },
			hints = { dnf = "libmatroska", pacman = "libmatroska", apt = "libmatroska7" },
		},
	},
	tags = { "c++", "library", "matroska", "multimedia" },
	sources = {
		{
			url = "https://dl.matroska.org/downloads/libmatroska/libmatroska-" .. version .. ".tar.xz",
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
					"zoi:@main/libebml:dev",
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
					"zoi:@main/libebml",
				},
			},
			dev = {
				required = {
					"zoi:@main/libebml:dev",
					"zoi:@main/libmatroska",
				},
			},
		},
	},
})

local src = "libmatroska-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libmatroska.so",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", { "-DBUILD_SHARED_LIBS=ON" })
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
		-- The staged library reports its version and renders a segment info
		-- element with a title.
		main = [==[
			cat > mkv-test.cc <<'EOF'
#include <matroska/KaxVersion.h>
#include <matroska/KaxInfo.h>
#include <matroska/KaxInfoData.h>
#include <ebml/MemIOCallback.h>
#include <string>
using namespace libebml;
using namespace libmatroska;
int main(int argc, char **argv) {
	if (KaxCodeVersion != std::string(argv[1])) return 1;
	KaxInfo info;
	GetChild<KaxTitle>(info).SetValueUTF8("Zoi");
	// mandatory elements without a default value
	GetChild<KaxMuxingApp>(info).SetValueUTF8("Zoi");
	GetChild<KaxWritingApp>(info).SetValueUTF8("Zoi");
	libebml::MemIOCallback out;
	info.Render(out);
	return out.GetDataBufferSize() > 0 ? 0 : 2;
}
EOF
			c++ -std=c++17 -o mkv-test mkv-test.cc -I"$SRC" -Ibuild -L"$ROOT/usr/lib" -l:libmatroska.so.7 -lebml
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./mkv-test "$VER"
		]==],
		dev = [==[
			test -f "$ROOT/usr/include/matroska/KaxSegment.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libmatroska)" = "$VER"
			ls "$ROOT"/usr/lib/cmake/Matroska/*.cmake >/dev/null
		]==],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
