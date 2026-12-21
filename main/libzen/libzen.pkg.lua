local version = ZOI.VERSION or "0.4.42"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the tag; the hash matches Arch Linux's sha512sums.
-- Upstream signs nothing.
local sha512 =
	"7c953bb4caaaad3c0f36ac6db7c0aada94f738b229c5e8ba29183811e04772aebfa3c372843bf3dbffee601cd191bfeee4448c70d0ce6f0a9b789a84cd7e1912"

-- ZenLib, MediaArea's C++ utility library, as Arch Linux builds it: the
-- autotools project in Project/GNU/Library, shared. main/libmediainfo is
-- built on it.
--   main: libzen.so.0
--   dev:  the headers, .so link and pkg-config file

metadata({
	name = "libzen",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "C++ utility library of MediaArea",
	website = "https://mediaarea.net/",
	git = "https://github.com/MediaArea/ZenLib",
	license = "Zlib",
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
		main = { "libzen.so" },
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
			libs = { "libzen.so.0" },
			hints = { dnf = "libzen", pacman = "libzen", apt = "libzen0v5" },
		},
	},
	tags = { "c++", "library" },
	sources = {
		{
			url = "https://github.com/MediaArea/ZenLib/archive/v" .. version .. ".tar.gz",
			name = "libzen-" .. version .. ".tar.gz",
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
					"zoi:@core/gcc",
					"zoi:@core/libtool",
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
					"zoi:@main/libzen",
				},
			},
		},
	},
})

local src = "ZenLib-" .. version
local dir = src .. "/Project/GNU/Library"
local dev_files = { "usr/include", "usr/lib/libzen.so", "usr/lib/pkgconfig" }

function build()
	once.run("built", function()
		sh.run([[
			cd "$DIR"
			./autogen.sh
			./configure --prefix=/usr --enable-shared --disable-static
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

	zlicense(src .. "/License.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- No upstream tests (nor in Arch Linux): a Ztring conversion
		-- through the staged library.
		main = [[
			test -e "$ROOT/usr/lib/libzen.so.0"
			cat > t.cpp <<'EOF2'
#include <ZenLib/Ztring.h>
int main() {
	ZenLib::Ztring z;
	z.From_Number(42);
	return z.To_int32s() == 42 ? 0 : 1;
}
EOF2
			c++ t.cpp -o t -I"$SRC/Source" -DUNICODE -L"$ROOT/usr/lib" -l:libzen.so.0
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./t
			rm t.cpp t
		]],
		dev = [[
			test -f "$ROOT/usr/include/ZenLib/Ztring.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libzen)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
