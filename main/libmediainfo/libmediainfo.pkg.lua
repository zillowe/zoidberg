local version = ZOI.VERSION or "26.12"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Arch Linux's sha512sums.
-- Upstream signs nothing.
local sha512 =
	"2410ca2c158a3c92c3dbfb4a8b706f2ecd8c94d524b66c9fba514621d2a8d99e08b1e2872c8caab64aebe08eaeafd0e132f44c3d0b17bb88e264bdfe5e0df5de"

-- MediaInfoLib, the library behind MediaInfo, as Arch Linux builds it: the
-- autotools project in Project/GNU/Library, shared, with curl (remote
-- files), libmms (mms:// URLs) and Graphviz (graph output). TinyXML-2 is no
-- longer used: 26.12 has a parser of its own (tfsxml). localsearch's
-- MediaInfo extractor uses it.
--   main: libmediainfo.so.0
--   dev:  the headers, .so link and pkg-config file

metadata({
	name = "libmediainfo",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library that reads technical and tag information from media files",
	website = "https://mediaarea.net/en/MediaInfo",
	git = "https://github.com/MediaArea/MediaInfoLib",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "MediaArea.net SARL",
		website = "https://mediaarea.net/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libmediainfo.so" },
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
			libs = { "libmediainfo.so.0" },
			hints = { dnf = "libmediainfo", pacman = "libmediainfo", apt = "libmediainfo0v5" },
		},
	},
	tags = { "c++", "library", "multimedia", "metadata" },
	sources = {
		{
			url = "https://mediaarea.net/download/source/libmediainfo/"
				.. version
				.. "/libmediainfo_"
				.. version
				.. ".tar.xz",
			sha512 = sha512,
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
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/zlib",
					"zoi:@main/graphviz:dev",
					"zoi:@main/libmms:dev",
					"zoi:@main/libzen:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/zlib",
					"zoi:@main/graphviz",
					"zoi:@main/libmms",
					"zoi:@main/libzen",
				},
			},
			dev = {
				required = {
					-- its .pc file requires theirs
					"zoi:@main/graphviz:dev",
					"zoi:@main/libmediainfo",
					"zoi:@main/libzen:dev",
				},
			},
		},
	},
})

local src = "MediaInfoLib"
local dir = src .. "/Project/GNU/Library"
local dev_files = { "usr/include", "usr/lib/libmediainfo.so", "usr/lib/pkgconfig" }

function build()
	once.run("built", function()
		sh.run([[
			cd "$DIR"
			./autogen.sh
			./configure \
				--prefix=/usr \
				--enable-shared \
				--disable-static \
				--with-libcurl \
				--with-libmms \
				--with-graphviz
			sed -i -e 's/ -shared / -Wl,-O1,--as-needed\0/g' libtool
			make -j"$(nproc)"
		]], { DIR = dir })
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	sh.run([[make -C "$DIR" DESTDIR="$ROOT" install]], { DIR = dir })
	files.remove({ "usr/lib/*.la" })
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- No upstream tests (nor in Arch Linux): the staged library links
		-- its optional backends and reads a generated WAV file through the
		-- C API.
		main = [[
			lib="$ROOT/usr/lib/libmediainfo.so.0"
			for n in libzen libcurl libmms libgvc; do
				readelf -d "$lib" | grep -q "NEEDED.*$n"
			done
			python3 - <<'EOF2'
import wave
with wave.open("t.wav", "wb") as w:
    w.setnchannels(1); w.setsampwidth(2); w.setframerate(8000)
    w.writeframes(b"\0\0" * 8000)
EOF2
			cat > t.c <<'EOF2'
#include <dlfcn.h>
#include <stdio.h>
#include <string.h>
#include <wchar.h>
int main(int argc, char **argv) {
	void *h = dlopen(argv[1], RTLD_NOW);
	if (!h) return 1;
	void *(*New)(void) = (void *(*)(void))dlsym(h, "MediaInfoA_New");
	size_t (*Open)(void *, const char *) = (size_t (*)(void *, const char *))dlsym(h, "MediaInfoA_Open");
	const char *(*Inform)(void *, size_t) = (const char *(*)(void *, size_t))dlsym(h, "MediaInfoA_Inform");
	void *mi = New();
	if (!Open(mi, "t.wav")) return 1;
	const char *s = Inform(mi, 0);
	puts(s);
	return strstr(s, "Wave") ? 0 : 1;
}
EOF2
			cc t.c -o t -ldl
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./t "$lib"
			rm t.c t t.wav
		]],
		dev = [[
			test -f "$ROOT/usr/include/MediaInfo/MediaInfo.h"
			# Its Requires (libzen) is not in this root: read the file.
			grep -q "^Version: $VER" "$ROOT/usr/lib/pkgconfig/libmediainfo.pc"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
