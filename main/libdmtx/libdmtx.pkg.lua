local version = ZOI.VERSION or "0.7.8"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the tag; the hash matches Gentoo's Manifest and
-- Alpine Linux's sha512sums. Arch Linux builds the git tag. Upstream
-- publishes no signature.
local sha512 =
	"2796b2a43d2e83732bd9e9c3d4c702c3b40f55453713d968cf8927534952af3891c8e1f650650e4d47e9c58f50b23f43e2653e2b9ea474359a00dcd097b6bf00"

-- As Arch Linux builds it: the build system regenerated, the shared
-- library, upstream's tests. main has libdmtx; dev the header, .so link,
-- pkg-config file and manual page.

metadata({
	name = "libdmtx",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library for reading and writing Data Matrix 2D barcodes",
	website = "https://github.com/dmtx/libdmtx",
	git = "https://github.com/dmtx/libdmtx",
	-- As Alpine Linux (Arch Linux names the same text LicenseRef-libdmtx).
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Mike Laughton and the libdmtx contributors",
		website = "https://github.com/dmtx/libdmtx",
	},
	-- main: libdmtx.so.0
	-- dev: the header, libdmtx.so, pkg-config file and manual page
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libdmtx.so" },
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
			libs = { "libdmtx.so.0" },
			hints = { dnf = "libdmtx", pacman = "libdmtx", apt = "libdmtx0t64" },
		},
	},
	tags = {
		"c",
		"library",
		"barcode",
	},
	sources = {
		{
			url = "https://github.com/dmtx/libdmtx/archive/v" .. version .. "/libdmtx-" .. version .. ".tar.gz",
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
					"zoi:@main/libdmtx",
				},
			},
		},
	},
})

local src = "libdmtx-" .. version
local dev_files = { "usr/include", "usr/lib/libdmtx.so", "usr/lib/pkgconfig", "usr/share/man" }

function prepare()
	once.run("prepared", function()
		sh.run([[cd "$SRC" && autoreconf -vi]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static" })
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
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
		-- Upstream's checks, then an encode and decode round trip through
		-- the staged library.
		main = [[
			make -C "$SRC" check
			test -e "$ROOT/usr/lib/libdmtx.so.0"
			cat > t.c <<'EOF'
#include <dmtx.h>
#include <string.h>
int main(void) {
	unsigned char msg[] = "Zoidberg";
	DmtxEncode *enc = dmtxEncodeCreate();
	dmtxEncodeDataMatrix(enc, strlen((char *)msg), msg);
	DmtxImage *img = dmtxImageCreate(enc->image->pxl, enc->image->width, enc->image->height, DmtxPack24bppRGB);
	DmtxDecode *dec = dmtxDecodeCreate(img, 1);
	DmtxRegion *reg = dmtxRegionFindNext(dec, NULL);
	if (!reg) return 1;
	DmtxMessage *m = dmtxDecodeMatrixRegion(dec, reg, DmtxUndefined);
	return m && memcmp(m->output, msg, sizeof msg - 1) == 0 ? 0 : 2;
}
EOF
			cc t.c -o t -I"$SRC" -L"$ROOT/usr/lib" -l:libdmtx.so.0
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./t
			rm t.c t
		]],
		dev = [[
			test -f "$ROOT/usr/include/dmtx.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libdmtx)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
