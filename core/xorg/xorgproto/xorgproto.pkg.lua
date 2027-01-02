local version = ZOI.VERSION or "2026.2"
local meson = REQUIRE("meson")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha512sums; the release is also checked against its
-- signature.
local sha512 =
	"a842ef6c83f93bfb13f566072a2c905ff7074aa20b581894564dc694718d772e0e3d13e10ed0092bae1efc1d94eb946e4325b1fbf16a415c3030f347f773d4b5"
-- Alan Coopersmith, who signs X.Org releases (listed by Arch Linux).
local signing_keys = {
	"3AB285232C46AE43D8E192F4DAB0F78EA6E7E2D2",
}

-- As Arch Linux: the X11 protocol headers and their pkg-config files, without
-- the Apple and Windows window-manager protocols (for XQuartz and XWin).
-- Upstream's one test (Arch Linux's check()) checks XF86keysym.h against the
-- kernel's input codes with python-libevdev; test() also compiles against
-- the staged headers.

metadata({
	name = "xorgproto",
	repo = "core/xorg",
	version = version,
	revision = "1",
	description = "Combined X.Org X11 protocol headers",
	website = "https://gitlab.freedesktop.org/xorg/proto/xorgproto",
	git = "https://gitlab.freedesktop.org/xorg/proto/xorgproto",
	-- As Arch Linux.
	license = "BSD-2-Clause AND HPND AND HPND-sell-variant AND ICU AND MIT AND MIT-open-group AND SGI-B-2.0 AND SMLNJ AND X11 AND X11-distribute-modifications-variant",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The X.Org Foundation",
		website = "https://www.x.org/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "c", "headers", "x11", "xorg", "protocol" },
	sources = {
		{
			url = "https://xorg.freedesktop.org/releases/individual/proto/xorgproto-" .. version .. ".tar.xz",
			sha512 = sha512,
			sig = ".sig",
			keys = signing_keys,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/xorg/util-macros",
					-- upstream's test (keysym-generator.py verify)
					"zoi:@core/python",
					"zoi:@main/python/libevdev",
				},
			},
		},
	},
})

local src = "xorgproto-" .. version

function build()
	meson.setup(src, "build", {})
	meson.compile("build")
end

function package()
	meson.install("build")
	sh.run([[
		rm -f "$ROOT"/usr/include/X11/extensions/apple* "$ROOT"/usr/share/pkgconfig/applewmproto.pc
		rm -f "$ROOT"/usr/include/X11/extensions/windows* "$ROOT"/usr/share/pkgconfig/windowswmproto.pc
	]])
	sh.run([[install -Dm644 "$SRC/PM_spec" "$ROOT/usr/share/doc/xorgproto/PM_spec"]], { SRC = src })
	zlicense(src .. "/COPYING-x11proto")
	sh.run(
		[[
		for f in "$SRC"/COPYING-*; do
			case "${f##*/}" in
				COPYING-applewmproto | COPYING-windowswmproto) ;;
				COPYING-evieproto | COPYING-fontcacheproto | COPYING-lg3dproto) ;;
				COPYING-printproto | COPYING-xcalibrateproto | COPYING-xf86rushproto) ;;
				*) install -Dm644 "$f" "$ROOT/usr/share/licenses/xorgproto/${f##*/}" ;;
			esac
		done
	]],
		{ SRC = src }
	)
end

function test()
	-- Upstream's keysym test, then: the headers compile, and their
	-- pkg-config files resolve.
	meson.test("build")
	sh.run([[
		test ! -e "$ROOT/usr/include/X11/extensions/applewmconst.h"
		pkg-config --exists --print-errors --with-path="$ROOT/usr/share/pkgconfig" \
			xproto kbproto xextproto renderproto randrproto inputproto fixesproto \
			damageproto compositeproto dri2proto dri3proto presentproto glproto
		w="$(mktemp -d "$PWD/xorgproto-test.XXXXXX")"
		cat > "$w/t.c" <<'C'
#include <X11/Xproto.h>
#include <X11/XF86keysym.h>
#include <X11/extensions/randrproto.h>
#include <X11/extensions/XI2proto.h>
#include <X11/extensions/presentproto.h>
int main(void) { return sizeof(xReq) == 4 && XF86XK_AudioMute != 0 ? 0 : 1; }
C
		gcc -I"$ROOT/usr/include" "$w/t.c" -o "$w/t"
		"$w/t"
		rm -rf "$w"
	]])
	return true
end
