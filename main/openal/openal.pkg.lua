local version = ZOI.VERSION or "1.25.2"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Gentoo's Manifest. Arch
-- Linux builds the git tag. Upstream publishes no signature.
local sha512 =
	"2881556cd21ee9aebfcbd256e385e8dc63f8e67c916e1d583f597d24184015aa608ca6b21802a236b7fbdb10a407c2dc2320494a1d79e9920fd1ca6a966d8a2f"

-- OpenAL Soft, as Arch Linux builds it: the PipeWire, PulseAudio, ALSA,
-- JACK, PortAudio and OSS backends, the utilities (openal-info, makemhr
-- with libmysofa, the alsoft-config GUI with Qt 6) and the example
-- programs (with the SDL3 ones), split as Arch Linux, with alsoft-config
-- (Arch keeps it in openal, with Qt 6 optional) on its own:
--   main:     libopenal, openal-info, makemhr, the HRTF and preset data and
--             the documentation [openal]
--   config:   alsoft-config, the Qt 6 settings editor
--   examples: the al* example programs [openal-examples]
--   dev:      the headers, .so link, pkg-config and CMake files
-- The SDL3 output backend stays off, as in Arch Linux (upstream's default).
--
-- Build cycle: alffplay (the examples) links @core/ffmpeg, and ffmpeg's
-- OpenAL capture device links this package. The very first build must
-- break it on ffmpeg's side: build ffmpeg without --enable-openal (and
-- without @main/openal in its dependencies), then this recipe, then
-- ffmpeg as is (see @core/ffmpeg).

metadata({
	name = "openal",
	repo = "main",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "OpenAL Soft: cross-platform 3D audio library, software implementation",
	website = "https://openal-soft.org/",
	git = "https://github.com/kcat/openal-soft",
	license = "LGPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Chris Robinson and the OpenAL Soft contributors",
		website = "https://openal-soft.org/",
	},
	sub_packages = { "main", "config", "examples", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "makemhr", "openal-info" },
		config = { "alsoft-config" },
		examples = {
			"alffplay",
			"alhrtf",
			"allatency",
			"alloopback",
			"almultireverb",
			"alplay",
			"alrecord",
			"alreverb",
			"alstream",
			"altonegen",
		},
		dev = {},
	},
	sub_provides = {
		main = { "libopenal.so" },
		config = {},
		examples = {},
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
			libs = { "libopenal.so.1" },
			hints = { dnf = "openal-soft", pacman = "openal", apt = "libopenal1" },
		},
	},
	tags = {
		"c++",
		"library",
		"audio",
		"3d",
		"gaming",
		"gui",
	},
	sources = {
		{
			url = "https://openal-soft.org/openal-releases/openal-soft-" .. version .. ".tar.bz2",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/alsa/lib:dev",
					"zoi:@core/cmake",
					-- alffplay (see the build cycle at the top)
					"zoi:@core/ffmpeg:dev",
					"zoi:@core/gcc",
					"zoi:@core/jack2:dev",
					"zoi:@core/libsndfile:dev",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/pulseaudio:dev",
					-- the SDL3 example programs
					"zoi:@core/sdl3:dev",
					"zoi:@main/fluidsynth:dev",
					-- alsoft-config
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/libmysofa:dev",
					"zoi:@main/pipewire:dev",
					"zoi:@main/portaudio:dev",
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
					"zoi:@main/libmysofa",
				},
				-- The backends are loaded at run time.
				optional = {
					"zoi:@main/pipewire:libs: the PipeWire backend",
					"zoi:@core/pulseaudio:libs: the PulseAudio backend",
					"zoi:@core/alsa/lib: the ALSA backend",
					"zoi:@core/jack2: the JACK backend",
					"zoi:@main/portaudio: the PortAudio backend",
					"zoi:@main/openal:config: alsoft-config, the settings editor",
				},
			},
			config = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@main/kde/qt6/base",
					"zoi:@main/openal",
				},
			},
			examples = {
				required = {
					"zoi:@core/ffmpeg:libs",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/libsndfile",
					"zoi:@core/sdl3",
					"zoi:@main/openal",
				},
			},
			dev = {
				required = {
					"zoi:@main/openal",
				},
			},
		},
	},
})

local src = "openal-soft-" .. version
local config_files = { "usr/bin/alsoft-config" }
local example_files = { "usr/bin/al*" }
local dev_files = { "usr/include", "usr/lib/libopenal.so", "usr/lib/pkgconfig", "usr/lib/cmake" }

function prepare()
	once.run("prepared", function()
		-- GCC 16's own std module tests macros that are not defined.
		sh.run(
			[[
			grep -q -e '-Werror=undef' "$SRC/CMakeLists.txt"
			sed -i 's/-Werror=undef/-Wundef/' "$SRC/CMakeLists.txt"
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DALSOFT_EXAMPLES=ON",
			"-DALSOFT_UTILS=ON",
			"-DALSOFT_NO_CONFIG_UTIL=OFF",
			"-DALSOFT_BACKEND_SDL3=OFF",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		files.remove(example_files)
		files.remove(dev_files)
		sh.run([[install -Dm644 "$SRC"/docs/* -t "$ROOT/usr/share/doc/openal/"]], { SRC = src })
	elseif sub == "config" then
		files.keep(config_files)
	elseif sub == "examples" then
		files.remove(config_files)
		files.keep(example_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- openal-info opens the null output device (no sound server here)
		-- through the staged library.
		main = [[
			test -e "$ROOT/usr/lib/libopenal.so.1"
			printf '[general]\ndrivers = null\n' > alsoft.ini
			ALSOFT_CONF="$PWD/alsoft.ini" LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/openal-info" | grep -q 'OpenAL Soft'
			rm alsoft.ini
			test -x "$ROOT/usr/bin/makemhr"
		]],
		-- alsoft-config needs a display: it links Qt 6 Widgets.
		config = [[
			readelf -d "$ROOT/usr/bin/alsoft-config" | grep -qF '[libQt6Widgets.so.6]'
		]],
		examples = [[
			test -x "$ROOT/usr/bin/altonegen"
			test -x "$ROOT/usr/bin/alplay"
			test ! -e "$ROOT/usr/bin/alsoft-config"
			readelf -d "$ROOT/usr/bin/alloopback" | grep -qF '[libSDL3.so.0]'
			readelf -d "$ROOT/usr/bin/alffplay" | grep -qF '[libSDL3.so.0]'
		]],
		dev = [[
			test -f "$ROOT/usr/include/AL/al.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion openal)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
