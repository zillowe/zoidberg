local version = ZOI.VERSION or "5.1.8"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Fedora's sources file
-- (sha512), and the tarball is checked against its signature with the key
-- Arch Linux lists for the git tag it builds.
local sha512 =
	"deceaa88fd6c6247d9803884289f618f945561cb618d399988672c1448b4f3e89cddd452b6b3f36b7353d6ccfe09e7f09c14192d1fed15d54ab704e3fde0e6d2"
-- Weng Xuetian, who signs fcitx releases (listed by Arch Linux).
local signing_keys = { "2CC8A0609AD2A479C65B6D5C8E8B898CBF2412F9" }

-- Fcitx 5's GTK input method modules and its GLib D-Bus client library,
-- as Arch Linux builds them: the GTK 3 and GTK 4 modules (no GTK 2) with
-- their probing tools, and libFcitx5GClient with its introspection data.
-- Split (Arch Linux ships one fcitx5-gtk package):
--   main: libFcitx5GClient and its typelib
--   dev:  headers, .so link, pkg-config file, CMake package and GIR
--   gtk3: the GTK 3 module
--   gtk4: the GTK 4 module
-- All but dev install by default, as Arch Linux's single package does.
-- GTK's hooks (@main/gnome/gtk3, gtk4) refresh the module caches.
-- Upstream has no tests; test() checks the staged modules.

metadata({
	name = "gtk",
	repo = "main/fcitx5",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Fcitx5 gtk im module and glib based dbus client library",
	website = "https://fcitx-im.org/",
	git = "https://github.com/fcitx/fcitx5-gtk",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Weng Xuetian and the fcitx contributors",
		website = "https://fcitx-im.org/",
	},
	sub_packages = { "main", "dev", "gtk3", "gtk4" },
	main_subs = { "main", "gtk3", "gtk4" },
	sub_bins = {
		main = {},
		dev = {},
		gtk3 = { "fcitx5-gtk3-immodule-probing" },
		gtk4 = { "fcitx5-gtk4-immodule-probing" },
	},
	sub_provides = {
		main = { "libFcitx5GClient.so" },
		dev = {},
		gtk3 = {},
		gtk4 = {},
	},
	replaces = { "@main/fcitx5-gtk<=5.1.8" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libFcitx5GClient.so.2" },
			hints = { dnf = "fcitx5-gtk", pacman = "fcitx5-gtk", apt = "libfcitx5gclient2" },
		},
		gtk3 = {
			hints = { dnf = "fcitx5-gtk3", pacman = "fcitx5-gtk", apt = "fcitx5-frontend-gtk3" },
		},
		gtk4 = {
			hints = { dnf = "fcitx5-gtk4", pacman = "fcitx5-gtk", apt = "fcitx5-frontend-gtk4" },
		},
	},
	tags = { "c", "input-method", "gtk", "i18n" },
	sources = {
		{
			url = "https://download.fcitx-im.org/fcitx5/fcitx5-gtk/fcitx5-gtk-" .. version .. ".tar.zst",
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
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/libxkbcommon",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/vulkan-headers",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@main/gnome/gtk3:dev",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/kde/extra-cmake-modules",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
				},
				optional = {
					"zoi:@main/fcitx5:the input method framework",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/fcitx5/gtk",
				},
			},
			gtk3 = {
				required = {
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libxkbcommon",
					"zoi:@core/xorg/libx11",
					"zoi:@main/fcitx5/gtk",
					"zoi:@main/gnome/gtk3",
				},
			},
			gtk4 = {
				required = {
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libxkbcommon",
					"zoi:@core/xorg/libx11",
					"zoi:@main/fcitx5/gtk",
					"zoi:@main/gnome/gtk4",
				},
			},
		},
	},
})

local src = "fcitx5-gtk-" .. version
local gtk_files = {
	gtk3 = { "usr/lib/gtk-3.0", "usr/bin/fcitx5-gtk3-immodule-probing" },
	gtk4 = { "usr/lib/gtk-4.0", "usr/bin/fcitx5-gtk4-immodule-probing" },
}
local dev_files = {
	"usr/include",
	"usr/lib/libFcitx5GClient.so",
	"usr/lib/pkgconfig",
	"usr/lib/cmake",
	"usr/share/gir-1.0",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DENABLE_GTK2_IM_MODULE=OFF",
			"-DENABLE_GTK3_IM_MODULE=ON",
			"-DENABLE_GTK4_IM_MODULE=ON",
			"-DENABLE_GIR=ON",
			-- Upstream sets it nowhere: Fcitx5GClient.pc has no version without it.
			"-DFCITX5_GTK_VERSION=" .. version,
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if gtk_files[sub] then
		files.keep(gtk_files[sub])
	else
		files.remove(gtk_files.gtk3)
		files.remove(gtk_files.gtk4)
		if sub == "main" then
			files.remove(dev_files)
		elseif sub == "dev" then
			files.keep(dev_files)
		end
	end

	zlicense(src .. "/LICENSES/LGPL-2.1-or-later.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			test -e "$ROOT/usr/lib/libFcitx5GClient.so.2"
			test -s "$ROOT/usr/lib/girepository-1.0/FcitxG-1.0.typelib"
		]],
		dev = [[
			test -f "$ROOT/usr/include/Fcitx5/GClient/fcitx-gclient/fcitxgclient.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion Fcitx5GClient)" = "$VER"
			test -s "$ROOT/usr/share/gir-1.0/FcitxG-1.0.gir"
		]],
		gtk3 = [[readelf -d "$ROOT"/usr/lib/gtk-3.0/3.0.0/immodules/im-fcitx5.so | grep -q 'libFcitx5GClient']],
		gtk4 = [[readelf -d "$ROOT"/usr/lib/gtk-4.0/4.0.0/immodules/libim-fcitx5.so | grep -q 'libFcitx5GClient']],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
