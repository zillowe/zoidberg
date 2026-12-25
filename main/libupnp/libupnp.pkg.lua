local version = ZOI.VERSION or "1.14.31"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag (pupnp), as Arch Linux builds it;
-- the hash matches Arch Linux's PKGBUILD (sha512). Upstream signs
-- nothing.
local sha512 =
	"be0f876adb7a0799187531cc83a29afd5bfe8f7772e909f88faf406e344f992ccb07ef410f7511766576bde8128478926e33cebfcfa8ed1ba15fe136e0bfc8c7"

-- The Portable UPnP SDK (pupnp: libupnp and libixml), the 1.14 series VLC
-- 3 is built against, as Arch Linux builds it with CMake: shared only,
-- non-blocking TCP connections and SO_REUSEADDR (Arch's options). VLC's
-- UPnP services discovery uses it (@main/vlc:plugin-upnp). Upstream's
-- tests run in test(), as Arch Linux's check().
-- Split into main (the libraries) and dev (headers, .so links, CMake
-- package and pkg-config file; Arch keeps them in the one package).

metadata({
	name = "libupnp",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Portable Open Source UPnP Development Kit",
	website = "https://pupnp.github.io/pupnp/",
	git = "https://github.com/pupnp/pupnp",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Intel Corporation, Marcelo Roberto Jimenez and the pupnp contributors",
		website = "https://github.com/pupnp/pupnp",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libupnp.so", "libixml.so" },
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
			libs = { "libupnp.so.17", "libixml.so.11" },
			hints = { dnf = "libupnp", pacman = "libupnp", apt = "libupnp17t64" },
		},
	},
	tags = { "c", "library", "upnp", "network" },
	sources = {
		{
			url = "https://github.com/pupnp/pupnp/archive/release-" .. version .. "/pupnp-release-" .. version .. ".tar.gz",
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
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@main/libupnp",
				},
			},
		},
	},
})

local src = "pupnp-release-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libixml.so",
	"usr/lib/libupnp.so",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DUPNP_BUILD_STATIC=OFF",
			"-Dblocking_tcp_connections=OFF",
			"-Dreuseaddr=ON",
			"-Wno-dev",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	-- As Arch Linux: the CMake files without their install components.
	sh.run([[sed -e 's|/COMPONENT||g' -e 's|/UPNP_Development||g' -i "$ROOT"/usr/lib/cmake/*/*.cmake]])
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
		-- Upstream's tests (Arch Linux's check()), then the staged libixml parses
		-- and prints a document.
		main = [==[
			ctest --test-dir build --output-on-failure
			cat > ixml-test.c <<'EOF'
#include <ixml.h>
#include <string.h>
int main(void) {
	IXML_Document *d = ixmlParseBuffer("<root><device name=\"zoi\"/></root>");
	if (!d) return 1;
	IXML_NodeList *l = ixmlDocument_getElementsByTagName(d, "device");
	if (!l || ixmlNodeList_length(l) != 1) return 2;
	const char *v = ixmlElement_getAttribute((IXML_Element *)ixmlNodeList_item(l, 0), "name");
	int ok = v && strcmp(v, "zoi") == 0;
	ixmlNodeList_free(l);
	ixmlDocument_free(d);
	return ok ? 0 : 3;
}
EOF
			cc -o ixml-test ixml-test.c -I"$SRC/ixml/inc" -I"$SRC/upnp/inc" -Ibuild/upnp/inc \
				-L"$ROOT/usr/lib" -l:libixml.so.11
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./ixml-test
		]==],
		dev = [==[
			test -f "$ROOT/usr/include/upnp/upnp.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libupnp)" = "$VER"
		]==],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
