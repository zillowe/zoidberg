local version = ZOI.VERSION or "20260214"
local sh = REQUIRE("sh")
-- QOI has no releases: this is the commit Fedora packages (its qoi.spec,
-- snapshot 20260214), as GitHub's archive of it; the hash matches
-- Fedora's sources file (sha512). Upstream signs nothing (Arch Linux
-- packages the latest git commit, unpinned).
local commit = "6fff9b70dd79b12f808b0acc5cb44fde9998725e"
local sha512 =
	"7e97b77da4353fffec157b2e08efc8d7574b345bff9dce5dd0e8f83107c47951930c2e73204467537c77c0668e2babee7c544227aa248f01595674dddd9e6ec4"

-- The "Quite OK Image Format" for fast, lossless image compression: the
-- single-header C library qoi.h, as Arch Linux's qoi installs it. GIMP's
-- QOI import/export plug-in is built with it. test() round-trips an image
-- through the staged header.

metadata({
	name = "qoi",
	repo = "main",
	version = version,
	revision = "1",
	description = "The Quite OK Image Format for fast, lossless image compression",
	website = "https://qoiformat.org/",
	git = "https://github.com/phoboslab/qoi",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Dominic Szablewski",
		website = "https://phoboslab.org/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		hints = { dnf = "qoi-devel", pacman = "qoi", apt = "libqoi-dev" },
	},
	tags = { "c", "library", "image", "header-only" },
	sources = {
		{
			url = "https://github.com/phoboslab/qoi/archive/" .. commit .. "/qoi-" .. commit .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/coreutils",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/gcc",
		},
	},
})

local src = "qoi-" .. commit

function package()
	sh.run([[install -Dm644 "$SRC/qoi.h" -t "$ROOT/usr/include"]], { SRC = src })
	zlicense(src .. "/LICENSE")
end

function test()
	-- A gradient encoded and decoded through the staged header comes back
	-- byte for byte.
	sh.run([[
		cat > qoi-test.c <<'EOF'
#define QOI_IMPLEMENTATION
#include <qoi.h>
#include <stdlib.h>
#include <string.h>
int main(void) {
	unsigned char px[16 * 16 * 4];
	for (int i = 0; i < 16 * 16; i++) {
		px[i * 4] = i; px[i * 4 + 1] = 255 - i; px[i * 4 + 2] = i / 2; px[i * 4 + 3] = 255;
	}
	qoi_desc d = { 16, 16, 4, QOI_SRGB }, o;
	int len = 0;
	void *enc = qoi_encode(px, &d, &len);
	if (!enc || len <= 0) return 1;
	unsigned char *dec = qoi_decode(enc, len, &o, 4);
	if (!dec || o.width != 16 || memcmp(dec, px, sizeof px) != 0) return 2;
	free(enc);
	free(dec);
	return 0;
}
EOF
		cc -o qoi-test qoi-test.c -I"$ROOT/usr/include"
		./qoi-test
	]])
	return true
end
