local version = ZOI.VERSION or "3.7.6"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the v3.7.6 tag, pinned by the sha256 in Arch
-- Linux's PKGBUILD (no sha512 is published for it). Upstream does not sign
-- releases.
local sha256 = "8c019a934189688e73fe1cd85e6768cc0bc120fe1f4a3310c889060283c9e083"

-- As Arch Linux: CMake, libavisynth with its default plugins in
-- /usr/lib/avisynth, Arch Linux's MIME type for .avs scripts
-- (avisynthplus.xml) and upstream's script icon, and Arch Linux's patch
-- (patches/, upstream commit b37efbe without its changelog hunks) for the
-- LTO build. The TimeStretch plugin is built with @main/soundtouch and the
-- ImageSeq plugin (ImageReader, ImageWriter) with @main/devil, both
-- optional at run time as in Arch Linux (AviSynth+ skips a plugin whose
-- library is missing).
-- Upstream has no test suite for Linux, so test() runs a script through
-- the C API.
--
-- core/ffmpeg's AviSynth demuxer (--enable-avisynth) loads libavisynth.so
-- at run time by that unversioned name, so the link is in main, not dev.

metadata({
	name = "avisynthplus",
	repo = "core",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "An improved version of the AviSynth frameserver",
	website = "https://avs-plus.net/",
	git = "https://github.com/AviSynth/AviSynthPlus",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The AviSynth+ developers",
		website = "https://avs-plus.net/",
	},
	-- main: libavisynth (and its unversioned link), the plugins, the MIME
	-- type and icons
	-- dev: the headers and the pkg-config file
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libavisynth.so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "c++", "library", "video", "frameserver", "scripting" },
	sources = {
		{
			url = "https://github.com/AviSynth/AviSynthPlus/archive/v"
				.. version
				.. "/avisynthplus-"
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
					"zoi:@core/cmake",
					"zoi:@core/gcc",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					-- the TimeStretch plugin
					"zoi:@main/soundtouch:dev",
					-- the ImageSeq plugin
					"zoi:@main/devil:dev",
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
					"zoi:@core/hicolor-icon-theme",
				},
				optional = {
					"zoi:@main/soundtouch: the TimeStretch plugin",
					"zoi:@main/devil: the ImageSeq plugin",
				},
			},
			dev = {
				required = {
					"zoi:@core/avisynthplus",
				},
			},
		},
	},
})

local src = "AviSynthPlus-" .. version
local build_dir = "build"

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			for p in "$PKGLUADIR"/patches/*.patch; do
				patch -d "$SRC" -Np1 -i "$p"
			done
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		cmake.configure(src, build_dir, {
			"-DBUILD_IMAGESEQ=ON",
			"-DBUILD_TIMESTRETCH=ON",
			"-Wno-dev",
		})
		cmake.build(build_dir)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole (with Arch Linux's MIME type and the icon in each
	-- rastered size), then each sub-package keeps its files.
	cmake.install(build_dir)
	sh.run(
		[[
		install -D -m644 "$PKGLUADIR/avisynthplus.xml" -t "$ROOT/usr/share/mime/packages"
		for icon in "$SRC"/distrib/Icons/Rastered/AvsPlusIcon*.png; do
			res="$(basename "$icon" .png)"
			res="${res##*[!0-9]}"
			test -n "$res" || continue
			install -D -m644 "$icon" "$ROOT/usr/share/icons/hicolor/${res}x${res}/mimetypes/avisynthplus-script.png"
		done
	]],
		{ SRC = src }
	)
	if sub == "main" then
		files.remove({ "usr/include", "usr/lib/pkgconfig" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/pkgconfig" })
	end

	zlicense(src .. "/distrib/gpl.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The unversioned name FFmpeg loads, the default plugins, and a
		-- script evaluated through the C API (built against the source's
		-- headers): a blank clip of the asked size, flipped.
		main = [[
			test -L "$ROOT/usr/lib/libavisynth.so"
			test -f "$ROOT/usr/lib/avisynth/libshibatch.so"
			test -f "$ROOT/usr/lib/avisynth/libconvertstacked.so"
			# TimeStretch, linked to SoundTouch.
			ts="$(ls "$ROOT"/usr/lib/avisynth/libtimestretch*.so)"
			readelf -d "$ts" | grep -q 'NEEDED.*\[libSoundTouch\.so'
			# ImageSeq, linked to DevIL.
			is="$(ls "$ROOT"/usr/lib/avisynth/libimageseq*.so)"
			readelf -d "$is" | grep -q 'NEEDED.*\[libIL\.so'
			test -f "$ROOT/usr/share/mime/packages/avisynthplus.xml"
			ls "$ROOT"/usr/share/icons/hicolor/*/mimetypes/avisynthplus-script.png >/dev/null
			w="$(mktemp -d "$PWD/avisynthplus-test.XXXXXX")"
			cat > "$w/t.c" <<'C'
#include <stdio.h>
#include <avisynth_c.h>
int main(void)
{
	AVS_ScriptEnvironment *env = avs_create_script_environment(AVISYNTH_INTERFACE_VERSION);
	if (!env)
		return 1;
	AVS_Value arg = avs_new_value_string("BlankClip(length=10, width=64, height=48, pixel_type=\"YV12\").FlipVertical()");
	AVS_Value v = avs_invoke(env, "Eval", arg, NULL);
	if (avs_is_error(v)) {
		fprintf(stderr, "%s\n", avs_as_error(v));
		return 2;
	}
	AVS_Clip *clip = avs_take_clip(v, env);
	const AVS_VideoInfo *vi = avs_get_video_info(clip);
	printf("%dx%d %d\n", vi->width, vi->height, vi->num_frames);
	avs_release_clip(clip);
	avs_release_value(v);
	avs_delete_script_environment(env);
	return 0;
}
C
			gcc -I"$SRC/avs_core/include" "$w/t.c" -o "$w/t" -L"$ROOT/usr/lib" -lavisynth
			test "$(LD_LIBRARY_PATH="$ROOT/usr/lib" "$w/t")" = "64x48 10"
			rm -rf "$w"
		]],
		dev = [[
			test -f "$ROOT/usr/include/avisynth/avisynth_c.h"
			test -f "$ROOT/usr/include/avisynth/avs/version.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" avisynth
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src })
	end
	return true
end
