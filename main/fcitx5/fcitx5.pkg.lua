local version = ZOI.VERSION or "5.1.25"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball with the English spelling dictionary in it
-- (the en_dict archive Arch Linux adds as a second source); the hash
-- matches Fedora's sources file (sha512), and the tarball is checked
-- against its signature with the key Arch Linux lists for the git tag it
-- builds.
local sha512 =
	"a33adf5056e47951e33b0ccbf12bc7a351458b3966a041fb8cf680aab107d0ca5818226b5b5b2785437b42d41e016ab81d7786369e8be7b56817a7f8d806f965"
-- Weng Xuetian, who signs fcitx releases (listed by Arch Linux).
local signing_keys = { "2CC8A0609AD2A479C65B6D5C8E8B898CBF2412F9" }

-- Fcitx 5, the input method framework KDE Plasma (and GNOME, through its
-- Wayland input method support) uses, as Arch Linux builds it: the
-- daemon with the classic UI (Cairo, Pango, librsvg, laid out by the
-- system's Yoga, @main/yoga), XIM for X11 clients (xcb-imdkit), the
-- Wayland frontends (with Plasma's protocols), the keyboard engine (XKB,
-- iso-codes, xkeyboard-config), Enchant word prediction (@main/enchant),
-- the emoji and spell modules with the English dictionary, systemd's
-- event loop and D-Bus, and the translations. Upstream's tests run in
-- test(), as Arch Linux's check() runs them. Split into main (Arch
-- Linux's fcitx5) and dev (headers, .so links, pkg-config files and CMake
-- packages, which Arch keeps in fcitx5). The GTK and Qt modules are
-- @main/fcitx5-gtk and @main/fcitx5-qt; the configuration tool
-- (fcitx5-configtool, on KDE Frameworks) is @main/kde/fcitx5-configtool.

metadata({
	name = "fcitx5",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Next generation of fcitx, cross-platform input method framework",
	website = "https://fcitx-im.org/",
	git = "https://github.com/fcitx/fcitx5",
	license = "LGPL-2.1-or-later AND Unicode-DFS-2016",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Weng Xuetian and the fcitx contributors",
		website = "https://fcitx-im.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "fcitx5", "fcitx5-configtool", "fcitx5-remote", "fcitx5-diagnose" },
		dev = {},
	},
	sub_provides = {
		main = { "libFcitx5Core.so", "libFcitx5Config.so", "libFcitx5Utils.so" },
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
			libs = { "libFcitx5Core.so.7" },
			commands = { "fcitx5" },
			hints = { dnf = "fcitx5", pacman = "fcitx5", apt = "fcitx5" },
		},
	},
	tags = { "c++", "input-method", "i18n", "desktop", "wayland" },
	sources = {
		{
			url = "https://download.fcitx-im.org/fcitx5/fcitx5/fcitx5-" .. version .. "_dict.tar.zst",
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
					"zoi:@core/dbus",
					"zoi:@core/expat",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/libxkbcommon",
					"zoi:@core/libxkbcommon:x11",
					"zoi:@core/ninja",
					"zoi:@core/nlohmann-json",
					"zoi:@core/pkgconf",
					"zoi:@core/systemd",
					"zoi:@core/util-linux",
					"zoi:@core/wayland",
					"zoi:@core/wayland-protocols",
					"zoi:@core/xkeyboard-config",
					"zoi:@core/xorg/libxcb:dev",
					"zoi:@core/xorg/libxkbfile:dev",
					"zoi:@core/xorg/xcb-util:dev",
					"zoi:@core/xorg/xcb-util-keysyms:dev",
					"zoi:@core/xorg/xcb-util-wm:dev",
					"zoi:@core/zlib",
					"zoi:@main/cairo:dev",
					"zoi:@main/enchant:dev",
					"zoi:@main/gdk-pixbuf2:dev",
					"zoi:@main/iso-codes",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/plasma-wayland-protocols",
					"zoi:@main/librsvg:dev",
					"zoi:@main/pango:dev",
					"zoi:@main/xcb-imdkit",
					"zoi:@main/yoga:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/dbus",
					"zoi:@core/expat",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libxkbcommon",
					"zoi:@core/libxkbcommon:x11",
					"zoi:@core/systemd",
					"zoi:@core/systemd:libs",
					"zoi:@core/util-linux:libs",
					"zoi:@core/wayland",
					"zoi:@core/xkeyboard-config",
					"zoi:@core/xorg/libxcb",
					"zoi:@core/xorg/libxkbfile",
					"zoi:@core/xorg/xcb-util",
					"zoi:@core/xorg/xcb-util-keysyms",
					"zoi:@core/xorg/xcb-util-wm",
					"zoi:@core/zlib",
					"zoi:@main/cairo",
					"zoi:@main/enchant",
					"zoi:@main/gdk-pixbuf2",
					"zoi:@main/iso-codes",
					"zoi:@main/libglvnd",
					"zoi:@main/librsvg",
					"zoi:@main/pango",
					"zoi:@main/xcb-imdkit",
					"zoi:@main/yoga",
				},
			},
			dev = {
				required = {
					"zoi:@main/fcitx5",
				},
			},
		},
	},
})

local src = "fcitx5-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libFcitx5*.so",
	"usr/lib/pkgconfig",
	"usr/lib/cmake",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DCMAKE_INSTALL_SYSCONFDIR=/etc",
			"-DCMAKE_INSTALL_LIBEXECDIR=/usr/lib",
			"-DUSE_SYSTEM_YOGA=ON",
			"-DUSE_SYSTEM_PLASMA_WAYLAND_PROTOCOLS=ON",
			"-DENABLE_DOC=OFF",
		})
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

	zlicense(src .. "/LICENSES/LGPL-2.1-or-later.txt")
	zlicense(src .. "/LICENSES/Unicode-DFS-2016.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (as Arch Linux's check()), then the staged
		-- daemon and data.
		main = [[
			ctest --test-dir build --output-on-failure
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			"$ROOT/usr/bin/fcitx5" --version | grep -F "$VER"
			test -s "$ROOT/usr/share/fcitx5/spell/en_dict.fscd"
			test -e "$ROOT/usr/lib/fcitx5/libclassicui.so"
			readelf -d "$ROOT/usr/lib/fcitx5/libclassicui.so" | grep -q 'libyogacore'
			readelf -d "$ROOT/usr/lib/fcitx5/libclassicui.so" | grep -q 'librsvg-2'
			test -e "$ROOT/usr/lib/fcitx5/libspell.so"
			readelf -d "$ROOT/usr/lib/fcitx5/libspell.so" | grep -q 'libenchant-2'
			test -e "$ROOT/usr/lib/fcitx5/libwaylandim.so"
			test -e "$ROOT/usr/lib/fcitx5/libxim.so"
		]],
		dev = [[
			test -f "$ROOT/usr/include/Fcitx5/Core/fcitx/instance.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion Fcitx5Core)" = "$VER"
			test -f "$ROOT/usr/lib/cmake/Fcitx5Core/Fcitx5CoreConfig.cmake"
		]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
