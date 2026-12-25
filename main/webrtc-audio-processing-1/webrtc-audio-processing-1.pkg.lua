local version = ZOI.VERSION or "1.3"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Gentoo's Manifest. Arch Linux
-- builds the signed git tag, which needs a checkout; the tarball is not
-- signed.
local sha512 =
	"daabaed06ff9d1d4076b2abba14efbbebeb8930b14a99fb47974399d2812f3f851e3d6a691b09fbcfb1a3535c6ade967bac4c17a3728f3138b302e3b844c5c67"

-- The 1.x series (the API PipeWire's echo canceller uses), as Arch Linux
-- builds it: C++17 against the system Abseil, with Arch's GCC 15 fix
-- (patches/, from upstream's e9c78dc4). main has the processing and coding
-- libraries; dev the headers, .so links and pkg-config files.

metadata({
	name = "webrtc-audio-processing-1",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "AudioProcessing module from WebRTC: echo cancellation, noise suppression and gain control",
	website = "https://www.freedesktop.org/software/pulseaudio/webrtc-audio-processing/",
	git = "https://gitlab.freedesktop.org/pulseaudio/webrtc-audio-processing",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The WebRTC project authors and Arun Raghavan",
		website = "https://gitlab.freedesktop.org/pulseaudio/webrtc-audio-processing",
	},
	-- main: libwebrtc-audio-processing-1.so.3 and libwebrtc-audio-coding-1.so.3
	-- dev: the headers, .so links and pkg-config files
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libwebrtc-audio-coding-1.so", "libwebrtc-audio-processing-1.so" },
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
			libs = { "libwebrtc-audio-processing-1.so.3" },
			hints = {
				dnf = "webrtc-audio-processing",
				pacman = "webrtc-audio-processing-1",
				apt = "libwebrtc-audio-processing-1-3",
			},
		},
	},
	tags = {
		"c++",
		"library",
		"audio",
		"dsp",
		"webrtc",
	},
	sources = {
		{
			url = "https://freedesktop.org/software/pulseaudio/webrtc-audio-processing/webrtc-audio-processing-"
				.. version
				.. ".tar.xz",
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
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@main/abseil-cpp:dev",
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
					"zoi:@main/abseil-cpp",
				},
			},
			dev = {
				required = {
					"zoi:@main/abseil-cpp:dev",
					"zoi:@main/webrtc-audio-processing-1",
				},
			},
		},
	},
})

local src = "webrtc-audio-processing-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libwebrtc-audio-coding-1.so",
	"usr/lib/libwebrtc-audio-processing-1.so",
	"usr/lib/pkgconfig",
}

function prepare()
	once.run("prepared", function()
		sh.run([[
			for p in "$PKGLUADIR"/patches/*.patch; do
				patch -d "$SRC" -Np1 -i "$p"
			done
			# GCC 16's C++ headers no longer include <cstdint> for the many
			# files that use its types without it; and the installed header.
			sed -i "/^version_split = /i add_project_arguments('-include', 'cstdint', language : 'cpp')" "$SRC/meson.build"
			grep -q "'-include', 'cstdint'" "$SRC/meson.build"
			sed -i 's/^#include <stddef.h>  .*/&\n#include <stdint.h>/' "$SRC/webrtc/modules/audio_processing/include/audio_processing.h"
			grep -q '<stdint.h>' "$SRC/webrtc/modules/audio_processing/include/audio_processing.h"
		]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		-- gnustl is Android's C++ library; the NEON choice is ignored off
		-- ARM.
		meson.setup(src, "build", {
			"-Dcpp_std=c++17",
			"-Dgnustl=disabled",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (as Arch Linux's check()), then the staged
		-- libraries' exported API.
		main = [[
			meson test -C build --print-errorlogs
			test -e "$ROOT/usr/lib/libwebrtc-audio-processing-1.so.3"
			test -e "$ROOT/usr/lib/libwebrtc-audio-coding-1.so.3"
			nm -DC "$ROOT/usr/lib/libwebrtc-audio-processing-1.so.3" | grep -q 'AudioProcessingBuilder::Create'
		]],
		dev = [[
			test -f "$ROOT/usr/include/webrtc-audio-processing-1/modules/audio_processing/include/audio_processing.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion webrtc-audio-processing-1)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
