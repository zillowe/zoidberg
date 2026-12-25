local version = ZOI.VERSION or "81"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- The R81 sdist on PyPI, pinned by the sha256 PyPI publishes for it (Arch
-- Linux builds the git tag; Fedora is at R79). PyPI sdists are not
-- PGP-signed.
local sha256 = "3bf6c90ad737e8ffc5605b05a1ff29cd884f8632fbe0eb49a2705942073a96be"

-- As Arch Linux: one package, built as a wheel with meson-python and
-- installed with installer. The core, libvsscript, vspipe, the headers and
-- the pkg-config file live in the Python module's directory; Arch Linux's
-- links put the libraries (libvapoursynth.so.4,
-- libvapoursynth-script.so.0), the headers and vapoursynth.pc where other
-- programs look, and VSSCRIPT_PATH (profile.d, fish) names libvsscript.
-- Arch Linux's MIME type for .vpy scripts is vapoursynth.xml. Resizing
-- uses @core/zimg. The documentation needs Sphinx themes that are not
-- packaged and stays off.
--
-- core/ffmpeg's VapourSynth demuxer (--enable-vapoursynth) loads
-- libvapoursynth-script.so at run time by that unversioned name.

metadata({
	name = "vapoursynth",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A video processing framework with the future in mind",
	website = "https://www.vapoursynth.com/",
	git = "https://github.com/vapoursynth/vapoursynth",
	-- The core; the bundled Terminus font (the Text filter) is OFL-1.1.
	license = "LGPL-2.1-or-later AND OFL-1.1",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Fredrik Mellbin and the VapourSynth contributors",
		website = "https://www.vapoursynth.com/",
	},
	bins = { "vapoursynth", "vspipe" },
	provides = { "libvapoursynth.so", "libvapoursynth-script.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "vspipe" },
		hints = { dnf = "vapoursynth-tools", pacman = "vapoursynth" },
	},
	tags = { "c++", "python", "library", "video", "frameserver" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/v/vapoursynth/vapoursynth-" .. version .. ".tar.gz",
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
					"zoi:@core/gzip",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/cython",
					"zoi:@core/python/installer",
					"zoi:@core/python/meson-python",
					"zoi:@core/tar",
					-- declarations only (the Vulkan-backed filters load
					-- the driver at run time)
					"zoi:@core/vulkan-headers",
					"zoi:@core/zimg:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/python",
			"zoi:@core/zimg",
		},
	},
})

local src = "vapoursynth-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	sh.run(
		[[
		site="$(python3 -c 'import site; print(site.getsitepackages()[0])')"
		vs="$ROOT$site/vapoursynth"
		install -d -m755 "$ROOT/usr/include" "$ROOT/usr/lib/pkgconfig" "$vs/plugins"
		ln -sr "$vs/libvapoursynth.so.4" "$ROOT/usr/lib/libvapoursynth.so.4"
		ln -sr "$ROOT/usr/lib/libvapoursynth.so.4" "$ROOT/usr/lib/libvapoursynth.so"
		ln -sr "$vs/libvsscript.so" "$ROOT/usr/lib/libvapoursynth-script.so.0"
		ln -sr "$ROOT/usr/lib/libvapoursynth-script.so.0" "$ROOT/usr/lib/libvapoursynth-script.so"
		ln -sr "$vs/include" "$ROOT/usr/include/vapoursynth"
		ln -sr "$vs/pkgconfig/vapoursynth.pc" "$ROOT/usr/lib/pkgconfig/vapoursynth.pc"
		install -D -m644 "$PKGLUADIR/vapoursynth.xml" -t "$ROOT/usr/share/mime/packages"
		printf "export VSSCRIPT_PATH='%s'\n" "$site/vapoursynth/libvsscript.so" \
			| install -D -m644 /dev/stdin "$ROOT/etc/profile.d/vapoursynth.sh"
		printf "set --export --global VSSCRIPT_PATH '%s'\n" "$site/vapoursynth/libvsscript.so" \
			| install -D -m644 /dev/stdin "$ROOT/usr/share/fish/vendor_conf.d/vapoursynth.fish"
	]]
	)
	zlicense(src .. "/COPYING.LESSER")
	zlicense(src .. "/src/core/ter-116n.ofl.txt")
end

local check = [==[
import sys
import vapoursynth as vs
core = vs.core
assert core.core_version.release_major == int(sys.argv[1]), core.core_version
clip = core.std.BlankClip(width=64, height=48, format=vs.YUV420P8, length=4, color=[128, 128, 128])
# zimg: a resize and a format conversion (from YUV, it needs the matrix)
clip = core.resize.Bicubic(clip, width=32, height=24, format=vs.RGB24, matrix_in_s='709')
assert (clip.width, clip.height, clip.num_frames) == (32, 24, 4)
frame = clip.get_frame(0)
assert frame.format.name == 'RGB24', frame.format.name
assert hasattr(core, 'text') and hasattr(core, 'std')]==]

function test()
	-- The links and the profile, the module from the staged root (a blank
	-- clip through zimg's resizer), vspipe, and upstream's unit tests.
	-- VSScript finds Python in a configuration file of the user's, which it
	-- has the staged `vapoursynth config` write.
	sh.run(
		[=[
		test -e "$ROOT/usr/lib/libvapoursynth.so.4"
		test -e "$ROOT/usr/lib/libvapoursynth-script.so.0"
		test -e "$ROOT/usr/include/vapoursynth/VapourSynth4.h"
		test -e "$ROOT/usr/include/vapoursynth/VSScript4.h"
		pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" vapoursynth
		grep -q VSSCRIPT_PATH "$ROOT/etc/profile.d/vapoursynth.sh"
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		export PYTHONPATH="$site" PATH="$ROOT/usr/bin:$PATH" XDG_CONFIG_HOME="$PWD/vs-config"
		mkdir -p "$XDG_CONFIG_HOME"
		readelf -d "$site/vapoursynth/libvapoursynth.so.4" | grep -q 'NEEDED.*\[libzimg\.so'
		python3 -c "$CHECK" "$VER"
		"$site/vapoursynth/vspipe" --version | grep -F "$VER"
		cd "$SRC"
		python3 -m unittest discover -s test -p "*test.py"
	]=],
		{ SRC = src, VER = version, CHECK = check }
	)
	return true
end
