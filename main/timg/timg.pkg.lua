local version = ZOI.VERSION or "1.6.3"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream publishes no release tarball or signature; this is GitHub's
-- archive of the v1.6.3 tag, pinned by hash. The hash matches Fedora's
-- sources file and Alpine Linux's APKBUILD (sha512).
local sha512 =
	"eaec72f59fcff35a873d38acb1b7f93a55b812b11d58523716cc0338cb9c7cd2958c51d5956eabfb7988b2faae12009c5bb97347aa57d9aa80c6ed32bb5877ef"

-- Terminal image and video viewer. timg is not in Arch Linux's
-- repositories; it is built with the features its AUR package, Fedora and
-- Alpine Linux enable: images with GraphicsMagick, JPEG with libjpeg-turbo
-- (with libexif for the orientation), SVG with librsvg and cairo, PDF with
-- poppler-glib, video (and video devices such as v4l2) with FFmpeg, which
-- also scales (swscale), QOI and STB image loading (upstream's copies in
-- third_party, as Alpine Linux and the AUR package), and libdeflate. The
-- output modes are 24-bit colour Unicode half and quarter blocks, sixel
-- (libsixel), and the kitty and iTerm2 graphics protocols (built in).
-- Whole-slide microscopy images load through OpenSlide (main/openslide,
-- -DWITH_OPENSLIDE_SUPPORT, as the AUR package and Fedora). The manual page is upstream's pre-built one (regenerating it needs pandoc).

metadata({
	name = "timg",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Terminal image and video viewer, with sixel, kitty and iTerm2 graphics",
	website = "https://timg.sh/",
	git = "https://github.com/hzeller/timg",
	-- timg is GPL-2.0-only; the QOI loader (third_party/qoi) is MIT, the
	-- STB loader and resizer (third_party/stb) MIT or Unlicense.
	license = "GPL-2.0-only AND MIT AND (MIT OR Unlicense)",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Henner Zeller",
		website = "https://github.com/hzeller",
	},
	bins = { "timg" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "timg" },
		hints = { dnf = "timg", apt = "timg" },
	},
	tags = { "c++", "cli", "terminal", "image", "video", "viewer", "sixel" },
	sources = {
		{
			url = "https://github.com/hzeller/timg/archive/v" .. version .. "/timg-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cmake",
					-- The ffmpeg program makes the test video and QOI image.
					"zoi:@core/ffmpeg",
					"zoi:@core/ffmpeg:dev",
					"zoi:@core/gcc",
					"zoi:@core/glib2:devel",
					"zoi:@core/libdeflate",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@main/cairo:dev",
					-- gm makes the test images.
					"zoi:@main/graphicsmagick",
					"zoi:@main/graphicsmagick:dev",
					"zoi:@main/libexif:dev",
					"zoi:@main/librsvg:dev",
					"zoi:@main/libsixel:dev",
					"zoi:@main/openslide:dev",
					"zoi:@main/poppler:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/ffmpeg:libs",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/libdeflate",
			"zoi:@core/libjpeg-turbo",
			"zoi:@main/cairo",
			"zoi:@main/graphicsmagick",
			"zoi:@main/libexif",
			"zoi:@main/librsvg",
			"zoi:@main/libsixel",
			"zoi:@main/openslide",
			"zoi:@main/poppler:glib",
		},
	},
})

local src = "timg-" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DTIMG_VERSION_FROM_GIT=OFF",
			"-DWITH_VIDEO_DECODING=ON",
			"-DWITH_VIDEO_DEVICE=ON",
			"-DWITH_GRAPHICSMAGICK=ON",
			"-DWITH_TURBOJPEG=ON",
			"-DWITH_RSVG=ON",
			"-DWITH_POPPLER=ON",
			"-DWITH_STB_IMAGE=ON",
			"-DWITH_QOI_IMAGE=ON",
			"-DWITH_LIBSIXEL=ON",
			"-DWITH_OPENSLIDE_SUPPORT=ON",
		})
		cmake.build("build")
	end)
end

function package()
	cmake.install("build")

	zlicense(src .. "/LICENSE")
	zlicense(src .. "/third_party/README")
end

function test()
	-- Upstream has no tests. The staged timg lists its compiled-in
	-- features, then draws images of each format it decodes (PNG through
	-- GraphicsMagick, JPEG through libjpeg-turbo, QOI, SVG, PDF and a
	-- video) at a fixed size into a pipe, in each output mode: quarter and
	-- half blocks (24-bit colour), sixel, kitty and iTerm2.
	sh.run(
		[[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		timg="$ROOT/usr/bin/timg"
		ls "$ROOT"/usr/share/man/man1/timg.1* >/dev/null
		"$timg" --version > timg-version.txt 2>&1
		cat timg-version.txt
		for f in "timg $VER" 'Image decoding GraphicsMagick' 'Turbo JPEG' \
			'librsvg ' 'PDF rendering with poppler' 'QOI image loading' \
			'STB image loading' 'Resize: swscale' 'Video decoding' \
			'Libsixel version' 'libdeflate' 'iterm2, and kitty graphics output' \
			'Openslide '; do
			grep -qF "$f" timg-version.txt || { echo "missing feature: $f" >&2; exit 1; }
		done

		gm convert -size 64x48 gradient:red-blue timg-test.png
		gm convert timg-test.png timg-test.jpg
		gm convert timg-test.png timg-test.pdf
		ffmpeg -loglevel error -y -i timg-test.png timg-test.qoi
		ffmpeg -loglevel error -y -f lavfi -i testsrc=size=64x48:rate=5 -t 1 -c:v ffv1 timg-test.mkv
		printf '<svg xmlns="http://www.w3.org/2000/svg" width="64" height="48"><circle cx="32" cy="24" r="20" fill="#e66"/></svg>' > timg-test.svg

		esc="$(printf '\033')"
		for img in timg-test.png timg-test.jpg timg-test.qoi timg-test.svg timg-test.pdf; do
			"$timg" -g20x10 -pq "$img" | grep -q "$esc\[38;2;"
			"$timg" -g20x10 -ph "$img" | grep -q "$esc\[38;2;"
			"$timg" -g20x10 -ps "$img" | grep -q "${esc}P"
			"$timg" -g20x10 -pk "$img" | grep -q "${esc}_G"
			"$timg" -g20x10 -pi "$img" | grep -q "$esc]1337;File="
		done
		"$timg" -g20x10 -pq -V --frames=3 timg-test.mkv | grep -q "$esc\[38;2;"
		"$timg" -g20x10 -pk -V --frames=3 timg-test.mkv | grep -q "${esc}_G"
		rm -f timg-version.txt timg-test.*
	]],
		{ VER = version }
	)
	return true
end
