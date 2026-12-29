local version = ZOI.VERSION or "3.1.12"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (GitHub release asset, with its generated
-- configure script); the hash matches Arch Linux's PKGBUILD (sha256).
-- Upstream signs nothing.
local sha256 = "b6b99dde5c8f0822ae362606a0429628ee478f4ec943a156723841b742954707"

-- projectM 3, the MilkDrop-compatible music visualizer, as Arch Linux
-- builds it: libprojectM on OpenGL ES (Arch's --enable-gles), threaded,
-- with its presets and native presets, the SDL 2 player (projectMSDL, on
-- @core/sdl2-compat) and the Qt 5 PulseAudio visualizer. projectM 3 keeps
-- the C++ API VLC 3's projectM visualization is written for
-- (@main/vlc:plugins-visualization).
-- Split as Arch Linux's projectm, projectm-sdl and projectm-pulseaudio:
-- main (the library, presets and fonts), sdl, pulseaudio, and dev
-- (headers, .so link and pkg-config file; Arch keeps them in projectm).

metadata({
	name = "projectm",
	repo = "main",
	version = version,
	revision = "2",
	-- Without LTO: with it the libraries no longer export the inline functions
	-- and templates of their classes.
	build_flags = {
		cflags = { remove = { "-flto=auto", "-ffat-lto-objects" } },
		ldflags = { remove = { "-flto=auto" } },
	},
	debug = { sub_package = true },
	description = "Music visualizer which uses 3D accelerated iterative image based rendering",
	title = "projectM",
	long_description = [[
projectM draws moving pictures that follow the music. It plays the presets of MilkDrop, the visualization of the music player Winamp, and comes with a collection of them.

Its PulseAudio program follows whatever the computer plays.
]],
	screenshots = {
		{ url = "https://raw.githubusercontent.com/projectM-visualizer/projectm/v" .. version .. "/src/projectM-MusicPlugin/projectM%20screenshots/Screen%20Shot%202014-07-18%20at%202.16.09%20PM.png", caption = "One of the presets" },
		{ url = "https://raw.githubusercontent.com/projectM-visualizer/projectm/v" .. version .. "/src/projectM-MusicPlugin/projectM%20screenshots/Screen%20Shot%202014-07-18%20at%202.15.51%20PM.png" },
	},
	categories = { "media" },
	website = "https://github.com/projectM-visualizer/projectm",
	git = "https://github.com/projectM-visualizer/projectm",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The projectM developers",
		website = "https://github.com/projectM-visualizer/projectm",
	},
	sub_packages = { "main", "sdl", "pulseaudio", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		sdl = { "projectMSDL" },
		pulseaudio = { "projectM-pulseaudio" },
		dev = {},
	},
	sub_provides = {
		main = { "libprojectM.so" },
		sdl = {},
		pulseaudio = {},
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
			libs = { "libprojectM.so.3" },
			hints = { dnf = "libprojectM", pacman = "projectm", apt = "libprojectm3" },
		},
	},
	tags = { "visualization", "audio", "opengl", "library" },
	sources = {
		{
			url = "https://github.com/projectM-visualizer/projectm/releases/download/v"
				.. version
				.. "/projectM-"
				.. version
				.. ".tar.gz",
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/pulseaudio:dev",
					"zoi:@core/sdl2-compat:dev",
					"zoi:@main/glew:dev",
					"zoi:@main/glm",
					"zoi:@main/kde/qt5/base:dev",
					"zoi:@main/kde/qt5/tools",
					"zoi:@main/libglvnd",
					"zoi:@main/mesa",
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
					"zoi:@main/libglvnd",
				},
			},
			sdl = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/sdl2-compat",
					"zoi:@main/libglvnd",
					"zoi:@main/projectm",
				},
			},
			pulseaudio = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/hicolor-icon-theme",
					"zoi:@core/pulseaudio:libs",
					"zoi:@main/kde/qt5/base",
					"zoi:@main/libglvnd",
					"zoi:@main/projectm",
				},
			},
			dev = {
				required = {
					"zoi:@main/projectm",
				},
			},
		},
	},
})

local src = "projectM-" .. version
local sdl_files = { "usr/bin/projectMSDL" }
local pulseaudio_files = {
	"usr/bin/projectM-pulseaudio",
	"usr/share/applications/projectM-pulseaudio.desktop",
	"usr/share/icons",
	"usr/share/man/man1/projectM-pulseaudio.1",
}
local dev_files = {
	"usr/include",
	"usr/lib/libprojectM.so",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		-- The programs are linked with libtool's -static, which, with only
		-- the shared library built, leaves the build directory in their run
		-- path.
		sh.run([[sed -i -E 's/^(projectM\w*_LDFLAGS = )-static/\1/' "$SRC"/src/projectM-{sdl,test,pulseaudio}/Makefile.in]], {
			SRC = src,
		})
		autotools.configure(src, {
			"--disable-static",
			"--enable-gles",
			"--enable-sdl",
			"--enable-threading",
			"--enable-qt",
			"--enable-pulseaudio",
			"--disable-jack",
		})
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[
		find "$ROOT/usr/lib" -name '*.la' -delete
		find "$ROOT" -iname '.*' -type f -delete
	]])
	if sub == "main" then
		files.remove(sdl_files)
		files.remove(pulseaudio_files)
		files.remove(dev_files)
	elseif sub == "sdl" then
		files.keep(sdl_files)
	elseif sub == "pulseaudio" then
		files.keep(pulseaudio_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	-- The release tarball has no license file: this is LICENSE.txt of its git
	-- tag.
	zlicense("${pkgluadir}/files/COPYING", "COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged library with its presets and fonts, and its exported
		-- C++ API (projectM's constructor and PCM input, as VLC calls them).
		main = [[
			test -e "$ROOT/usr/lib/libprojectM.so.3"
			test -s "$ROOT/usr/share/projectM/config.inp"
			test -s "$ROOT/usr/share/projectM/fonts/Vera.ttf"
			test "$(find "$ROOT/usr/share/projectM/presets" -name '*.milk' | wc -l)" -gt 100
			nm -DC "$ROOT/usr/lib/libprojectM.so.3" | grep -q 'projectM::projectM(std::'
			nm -DC "$ROOT/usr/lib/libprojectM.so.3" | grep -q 'PCM::addPCMfloat'
		]],
		sdl = [[
			test -x "$ROOT/usr/bin/projectMSDL"
			readelf -d "$ROOT/usr/bin/projectMSDL" | grep -q 'libSDL2'
		]],
		pulseaudio = [[
			test -x "$ROOT/usr/bin/projectM-pulseaudio"
			readelf -d "$ROOT/usr/bin/projectM-pulseaudio" | grep -q 'libpulse'
		]],
		dev = [[
			test -f "$ROOT/usr/include/libprojectM/projectM.hpp"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libprojectM
		]],
	}
	sh.run(checks[sub] .. [[

		for b in "$ROOT"/usr/bin/*; do
			[ -e "$b" ] || continue
			if readelf -d "$b" | grep -E 'R(UN)?PATH.*zoi-build'; then exit 1; fi
		done
	]], {})
	return true
end
