local version = ZOI.VERSION or "0.2.47"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the tag; the hash matches Fedora's sources file
-- (SHA512). Arch Linux builds the git tag (its signature check is
-- commented out); no detached signature is published for 0.2.46.
local sha512 =
	"3375ccf04b95ae06a832fbfc90635189b5f28b6dd933a7a0d715b0cdd98aafd84c832d9a3a84b1f10892b95a0f5113c654a5f122746ce02a5f0a5ab0f1fea9ec"

-- ZVBI, the VBI capture and decoding library (teletext, closed captions),
-- as Arch Linux builds it: autogen.sh, programs in /usr/bin, PNG export
-- (libpng) and the X11 bits; the static library is dropped, as Arch
-- Linux's makepkg does. gst-plugins-bad's teletextdec uses it.
--   main: libzvbi.so.0, libzvbi-chains.so.0, zvbid, zvbi-chains,
--         zvbi-atsc-cc, zvbi-ntsc-cc, their manual pages and the
--         translations
--   dev:  the header, .so links and pkg-config file

metadata({
	name = "zvbi",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "VBI capture and decoding library",
	website = "https://github.com/zapping-vbi/zvbi",
	git = "https://github.com/zapping-vbi/zvbi",
	license = "GPL-2.0-or-later AND GPL-2.0-only AND LGPL-2.1-or-later AND MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Michael H. Schimek and the ZVBI contributors",
		website = "https://github.com/zapping-vbi/zvbi",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "zvbid", "zvbi-chains", "zvbi-atsc-cc", "zvbi-ntsc-cc" },
		dev = {},
	},
	sub_provides = {
		main = { "libzvbi.so", "libzvbi-chains.so" },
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
			libs = { "libzvbi.so.0" },
			hints = { dnf = "zvbi", pacman = "zvbi", apt = "libzvbi0t64" },
		},
	},
	tags = { "c", "library", "video", "teletext", "captions" },
	sources = {
		{
			url = "https://github.com/zapping-vbi/zvbi/archive/v" .. version .. "/zvbi-" .. version .. ".tar.gz",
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
					"zoi:@core/gettext",
					"zoi:@core/libpng",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/xorg/libx11:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/libpng",
					"zoi:@core/xorg/libx11",
				},
			},
			dev = {
				required = {
					"zoi:@main/zvbi",
				},
			},
		},
	},
})

local src = "zvbi-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libzvbi.so",
	"usr/lib/libzvbi-chains.so",
	"usr/lib/pkgconfig",
}

function prepare()
	once.run("prepared", function()
		sh.run([[cd "$SRC" && NOCONFIGURE=1 ./autogen.sh]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--sbindir=/usr/bin",
			"--disable-static",
		})
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[find "$ROOT/usr/lib" -name '*.la' -delete]])
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING.md")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests, then the staged library's PNG export and a
		-- teletext page decoder created through the staged library.
		main = [[
			make -C "$SRC" check
			readelf -d "$ROOT/usr/lib/libzvbi.so.0" | grep -q 'NEEDED.*libpng'
			test -e "$ROOT/usr/lib/libzvbi-chains.so.0"
			cat > t.c <<'EOF2'
#include <libzvbi.h>
int main(void) {
	vbi_decoder *d = vbi_decoder_new();
	if (!d) return 1;
	vbi_decoder_delete(d);
	unsigned int maj, min, mic;
	vbi_version(&maj, &min, &mic);
	return maj == 0 && min == 2 ? 0 : 1;
}
EOF2
			cc t.c -o t -I"$SRC/src" -L"$ROOT/usr/lib" -l:libzvbi.so.0
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./t
			rm t.c t
		]],
		dev = [[
			test -f "$ROOT/usr/include/libzvbi.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion zvbi-0.2)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
