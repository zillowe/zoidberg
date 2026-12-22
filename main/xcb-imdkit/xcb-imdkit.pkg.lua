local version = ZOI.VERSION or "1.0.11"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Fedora's sources file (SHA512); the release is also checked
-- against its signature. Arch Linux builds the signed git tag instead.
local sha512 =
	"0f5a98c028303f8be590047328ed417f21ae75cabc45016d5d90afa773c4ccf35d02b7f952f34466a9a171fe42268884cebe5336011730355fa0d180aeb43ec9"
-- Weng Xuetian, who signs fcitx releases (listed by Arch Linux).
local signing_keys = {
	"2CC8A0609AD2A479C65B6D5C8E8B898CBF2412F9",
}

-- As Arch Linux builds it (uthash from the system): the XIM protocol
-- library fcitx5 uses for X11 clients under Xwayland. The license notices
-- of the bundled Xlib i18n converters are installed as Arch Linux does.

metadata({
	name = "xcb-imdkit",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Input method development support for xcb",
	website = "https://github.com/fcitx/xcb-imdkit",
	git = "https://github.com/fcitx/xcb-imdkit",
	license = "HPND AND HPND-sell-variant AND LGPL-2.1-only AND X11",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Weng Xuetian and the fcitx contributors",
		website = "https://fcitx-im.org/",
	},
	provides = { "libxcb-imdkit.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libxcb-imdkit.so.1" },
		hints = { dnf = "xcb-imdkit", pacman = "xcb-imdkit" },
	},
	tags = { "c", "library", "x11", "xcb", "input-method" },
	sources = {
		{
			url = "https://download.fcitx-im.org/fcitx5/xcb-imdkit/xcb-imdkit-" .. version .. ".tar.zst",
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
					"zoi:@core/cmake",
					"zoi:@core/gcc",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/xorg/libxcb:dev",
					"zoi:@core/xorg/xcb-util:dev",
					"zoi:@core/xorg/xcb-util-keysyms:dev",
					"zoi:@core/xorg/xorgproto",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/uthash",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/xorg/libxcb",
			"zoi:@core/xorg/xcb-util",
			"zoi:@core/xorg/xcb-util-keysyms",
		},
	},
})

local src = "xcb-imdkit-" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build", { "-DUSE_SYSTEM_UTHASH=ON", "-DENABLE_TEST=ON" })
		cmake.build("build")
	end)
end

function package()
	cmake.install("build")
	zlicense(src .. "/LICENSES/LGPL-2.1-only.txt")
	-- The bundled converters' notices, as Arch Linux extracts them.
	sh.run(
		[[
		d="$ROOT/usr/share/licenses/xcb-imdkit"
		install -Dm644 "$SRC/src/xlibi18n/lcUniConv/COPYRIGHT" "$d/lcUniConv"
		sed -n '1,/^$/p' "$SRC/src/xlibi18n/lcCT.c" > "$d/lcCT"
		sed -n '1,/^\*\*.*\/$/p' "$SRC/src/xlibi18n/lcUTF8.c" > "$d/lcUTF8"
	]],
		{ SRC = src }
	)
end

function test()
	-- Upstream's tests (as Arch Linux's check()), then the staged library.
	sh.run(
		[[
		ctest --test-dir build --output-on-failure
		test -e "$ROOT/usr/lib/libxcb-imdkit.so.1"
		test -f "$ROOT/usr/include/xcb-imdkit/imclient.h"
		test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion xcb-imdkit)" = "$VER"
	]],
		{ VER = version }
	)
	return true
end
