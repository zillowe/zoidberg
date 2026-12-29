-- Version: NVIDIA releases nvidia-settings with each driver; keep it at
-- @extra/nvidia-utils' version.
local version = ZOI.VERSION or "620.85.02"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the 620.85.02 tag, pinned by the sha512 in Arch
-- Linux's PKGBUILD. Upstream signs nothing.
local sha512 =
	"dbf84f961728f50becdca32aed844eb25ac1c6f4b3690263c7d30f7e57d8282657badcf9c41f37d39af8dae9c24788437df8481a4f2c9a00c7f5b5b46a4a7d7f"

-- NVIDIA's driver configuration tool (GPL) and the NV-CONTROL X extension
-- client library (libXNVCtrl, MIT), as Arch Linux builds nvidia-settings
-- and libxnvctrl: GTK 3 interface, system jansson, libXNVCtrl also built
-- as a shared library (Arch Linux's patch in patches/), the desktop entry
-- and icon. Free software, so in main; it only does something with
-- NVIDIA's proprietary driver (@extra/nvidia-utils), which it loads at run
-- time (NVML) and talks to over NV-CONTROL, so that is an optional
-- dependency. Split as Arch Linux splits it (its package names in
-- brackets):
--   main:       nvidia-settings and its GTK 3 library [nvidia-settings]
--   libxnvctrl: libXNVCtrl.so.0 [libxnvctrl]
--   dev:        libXNVCtrl's headers, static library and .so link, and
--               the NV-CONTROL documentation and samples [libxnvctrl]

metadata({
	name = "nvidia-settings",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Tool for configuring the NVIDIA graphics driver",
	long_description = [[
This program shows and changes the settings of NVIDIA graphics cards.

- Displays, their resolution and arrangement
- Colors and image quality
- Clock speeds, temperature and fans
- The use of the card and its memory

It only works with NVIDIA's own driver. Many of the settings need an X server and are not there with Wayland.
]],
	categories = { "system" },
	website = "https://github.com/NVIDIA/nvidia-settings",
	git = "https://github.com/NVIDIA/nvidia-settings",
	license = "GPL-2.0-only AND MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "NVIDIA Corporation",
		website = "https://github.com/NVIDIA/nvidia-settings",
	},
	sub_packages = { "main", "libxnvctrl", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "nvidia-settings" },
		libxnvctrl = {},
		dev = {},
	},
	sub_provides = {
		main = {},
		libxnvctrl = { "libXNVCtrl.so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	sub_compat = {
		main = {
			commands = { "nvidia-settings" },
			hints = { pacman = "nvidia-settings", apt = "nvidia-settings" },
		},
	},
	tags = { "c", "gtk", "gui", "nvidia", "settings", "driver" },
	sources = {
		{
			url = "https://github.com/NVIDIA/nvidia-settings/archive/" .. version .. ".tar.gz",
			name = "nvidia-settings-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/jansson",
					"zoi:@core/libvdpau",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/vulkan-headers",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxext:dev",
					"zoi:@core/xorg/libxv:dev",
					"zoi:@core/xorg/libxxf86vm:dev",
					"zoi:@main/gnome/gtk3:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/jansson",
					"zoi:@core/libvdpau",
					"zoi:@core/xorg/libx11",
					"zoi:@core/xorg/libxext",
					"zoi:@core/xorg/libxv",
					-- Gamma ramps.
					"zoi:@core/xorg/libxxf86vm",
					"zoi:@main/gnome/gtk3",
				},
				optional = {
					"zoi:@extra/nvidia-utils: the NVIDIA driver it configures",
				},
			},
			libxnvctrl = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/xorg/libx11",
					"zoi:@core/xorg/libxext",
				},
			},
			dev = {
				required = {
					"zoi:@main/nvidia-settings:libxnvctrl",
				},
			},
		},
	},
})

local src = "nvidia-settings-" .. version
-- Arch Linux's make options.
local make_opts = "PREFIX=/usr OUTPUTDIR=out NV_USE_BUNDLED_LIBJANSSON=0"
-- Not SRC: the Makefile adds its sources to a variable of that name.
local env = { TREE = src, OPTS = make_opts }

function prepare()
	once.run("prepared", function()
		sh.run([[patch -d "$TREE" -Np1 -i "$PKGLUADIR/patches/0001-build-shared-libxnvctrl.patch"]], env)
	end)
end

function build()
	once.run("built", function()
		sh.run(
			[[
			export CFLAGS="${CFLAGS:-} -ffat-lto-objects"
			make -C "$TREE" $OPTS
		]],
			env
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	if sub == "main" then
		sh.run(
			[[
			make -C "$TREE" $OPTS DESTDIR="$ROOT" install
			install -Dm644 "$TREE/doc/nvidia-settings.desktop" "$ROOT/usr/share/applications/nvidia-settings.desktop"
			install -Dm644 "$TREE/doc/nvidia-settings.png" "$ROOT/usr/share/pixmaps/nvidia-settings.png"
			sed -e 's:__UTILS_PATH__:/usr/bin:' \
				-e 's:__PIXMAP_PATH__:/usr/share/pixmaps:' \
				-e 's/__NVIDIA_SETTINGS_DESKTOP_CATEGORIES__/Settings;HardwareSettings;/' \
				-e 's/Icon=.*/Icon=nvidia-settings/' \
				-i "$ROOT/usr/share/applications/nvidia-settings.desktop"
		]],
			env
		)
		zlicense(src .. "/COPYING")
		return
	end

	-- libXNVCtrl, as Arch Linux's libxnvctrl; its licence is the comment at
	-- the top of NVCtrl.c.
	sh.run(
		[[
		install -Dm644 "$TREE"/doc/NV-CONTROL-API.txt "$TREE"/doc/FRAMELOCK.txt -t "$ROOT/usr/share/doc/libxnvctrl"
		install -Dm644 "$TREE"/samples/Makefile "$TREE"/samples/README "$TREE"/samples/*.c "$TREE"/samples/*.h \
			"$TREE"/samples/*.mk -t "$ROOT/usr/share/doc/libxnvctrl/samples"
		install -Dm644 "$TREE"/src/libXNVCtrl/*.h -t "$ROOT/usr/include/NVCtrl"
		install -d "$ROOT/usr/lib"
		cp -P "$TREE"/src/out/libXNVCtrl.* "$ROOT/usr/lib/"
		sed -n '/Copyright/,/^ \*\//{/^ \*\//d;s/^ \*\( \|$\)//;p}' "$TREE/src/libXNVCtrl/NVCtrl.c" > LICENSE.libxnvctrl
	]],
		env
	)
	local dev_files = { "usr/include", "usr/lib/libXNVCtrl.a", "usr/lib/libXNVCtrl.so", "usr/share/doc" }
	if sub == "libxnvctrl" then
		files.remove(dev_files)
	else
		files.keep(dev_files)
	end
	zlicense("LICENSE.libxnvctrl", "LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged program prints its version (without a display), and
		-- its GTK 3 library and desktop entry are in place.
		main = [[
			"$ROOT/usr/bin/nvidia-settings" --version | grep -q "$VER"
			test -f "$ROOT/usr/lib/libnvidia-gtk3.so.$VER"
			grep -q '^Icon=nvidia-settings$' "$ROOT/usr/share/applications/nvidia-settings.desktop"
			! grep -q '__UTILS_PATH__' "$ROOT/usr/share/applications/nvidia-settings.desktop"
		]],
		libxnvctrl = [[
			test -e "$ROOT/usr/lib/libXNVCtrl.so.0"
			nm -D --defined-only "$ROOT/usr/lib/libXNVCtrl.so.0" | grep -q ' XNVCTRLQueryExtension$'
			grep -q 'Permission is hereby granted' LICENSE.libxnvctrl
		]],
		dev = [[
			test -f "$ROOT/usr/include/NVCtrl/NVCtrl.h"
			test -f "$ROOT/usr/lib/libXNVCtrl.a"
			test -L "$ROOT/usr/lib/libXNVCtrl.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
