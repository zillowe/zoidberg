local version = ZOI.VERSION or "6.140.1"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Qt WebEngine is released on its own since Chromium 140 (6.<chromium>.N,
-- under official_releases/qtwebengine/); it builds against Qt 6.12. The
-- hash is upstream's published checksum file (the archive's .sha256 next
-- to it on download.qt.io, also shown on its mirrorlist page). The Qt
-- Project signs no release archives.
local sha256 = "41178e50c07c5c2d33e6852b7eca50a45124a492872fc0cad6ad056cb4e6f9d3"
local series = version:match("^(%d+%.%d+)")

-- Qt WebEngine (Chromium for Qt: QtWebEngineCore, Widgets, Quick) and Qt
-- PDF (PDFium), as Arch Linux builds them in one qt6-webengine package:
-- system FFmpeg (with the proprietary codecs it decodes: H.264, AAC),
-- ICU, re2 and OpenH264, Kerberos (SPNEGO) and PipeWire screen capture for
-- WebRTC under Wayland. Everything else is Chromium's bundled copy, as in
-- Arch Linux (libvpx among them: Chromium needs a newer one than the
-- system's when VA-API is on; libevent, hunspell). The spellchecker is on:
-- qwebengine_convert_dict turns hunspell dictionaries into .bdic files.
-- Arch Linux also lists perf in makedepends; it is not listed here, as
-- nothing in Qt's configure checks asks for it.
-- The build needs a lot of memory and time: it runs on the xlarge runner
-- (as core/llvm). No debug sub-package: Chromium's debug info is several
-- GB and would not fit the runner.
-- main has the libraries, QtWebEngineProcess, resources, translations,
-- QML modules and designer plugin; dev the headers, .so links, CMake
-- packages, pkg-config files, mkspecs, metatypes and module descriptions.
-- Not run: upstream's tests (auto tests need a display and network).
-- test() checks the system libraries are linked, converts a hunspell
-- dictionary and opens a PDF with Qt PDF offscreen.

metadata({
	name = "webengine",
	repo = "main/kde/qt6",
	version = version,
	revision = "1",
	description = "Provides support for web applications using the Chromium browser project",
	website = "https://www.qt.io",
	git = "https://code.qt.io/qt/qtwebengine.git",
	license = "(LGPL-3.0-only OR GPL-3.0-only WITH Qt-GPL-exception-1.0 OR LicenseRef-Qt-Commercial) AND BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Qt Company and the Chromium authors",
		website = "https://www.qt.io",
	},
	-- main: libQt6WebEngine*.so.6, libQt6Pdf*.so.6, QtWebEngineProcess,
	--   qwebengine_convert_dict, resources, locales, QML modules, plugins
	-- dev: headers, .so links, CMake packages, pkg-config files, mkspecs,
	--   metatypes and module descriptions
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = {
			"libQt6WebEngineCore.so",
			"libQt6WebEngineWidgets.so",
			"libQt6WebEngineQuick.so",
			"libQt6Pdf.so",
			"libQt6PdfWidgets.so",
			"libQt6PdfQuick.so",
		},
		dev = {},
	},
	replaces = { "@main/kde/qt6-webengine<=6.140.1" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	ci = {
		-- Chromium: hours of compiling and several GB of memory per job, so
		-- the largest runner (32 vCPUs) and more than the default 3 hours.
		tags = {
			["linux-amd64"] = "saas-linux-2xlarge-amd64",
			linux = "saas-linux-2xlarge-amd64",
		},
		timeout = "5h",
	},
	types = { "source" },
	quiet = { "build" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libQt6WebEngineCore.so.6", "libQt6Pdf.so.6" },
			hints = {
				dnf = "qt6-qtwebengine",
				pacman = "qt6-webengine",
				apt = "libqt6webenginecore6",
			},
		},
	},
	tags = { "qt", "qt6", "web", "browser", "chromium", "pdf", "library" },
	sources = {
		{
			url = "https://download.qt.io/official_releases/qtwebengine/"
				.. series
				.. "/"
				.. version
				.. "/src/qtwebengine-everywhere-src-"
				.. version
				.. ".tar.xz",
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bison",
					"zoi:@core/cmake",
					"zoi:@core/flex",
					"zoi:@core/gcc",
					"zoi:@core/gperf",
					"zoi:@core/ninja",
					"zoi:@core/nodejs",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@main/python/html5lib",
					"zoi:@core/jsoncpp",
					"zoi:@main/libepoxy",
					"zoi:@core/pulseaudio:dev",
					"zoi:@core/libva",
					"zoi:@core/xorg/libxcursor:dev",
					"zoi:@main/pipewire:dev",
					"zoi:@core/krb5",
					"zoi:@core/libdrm",
					"zoi:@core/xorg/libxshmfence:dev",
					-- the libraries main links (headers and .so links)
					"zoi:@core/alsa/lib:dev",
					"zoi:@core/dbus",
					"zoi:@core/expat",
					"zoi:@core/ffmpeg:dev",
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					"zoi:@core/glib2:devel",
					"zoi:@core/harfbuzz",
					"zoi:@core/icu",
					"zoi:@core/lcms2:dev",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libpng",
					"zoi:@core/libxkbcommon",
					"zoi:@core/libxml2",
					"zoi:@core/libxslt",
					"zoi:@core/nspr",
					"zoi:@core/nss",
					"zoi:@core/systemd:libs",
					-- the Khronos headers (configure's mesa-headers check)
					"zoi:@main/libglvnd",
					"zoi:@main/mesa",
					"zoi:@core/libtiff:dev",
					"zoi:@core/libwebp:dev",
					"zoi:@core/openjpeg2:dev",
					"zoi:@core/opus:dev",
					"zoi:@core/snappy:dev",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxcb:dev",
					"zoi:@core/xorg/libxcomposite:dev",
					"zoi:@core/xorg/libxdamage:dev",
					"zoi:@core/xorg/libxext:dev",
					"zoi:@core/xorg/libxfixes:dev",
					"zoi:@core/xorg/libxkbfile:dev",
					"zoi:@core/xorg/libxrandr:dev",
					"zoi:@core/xorg/libxtst:dev",
					"zoi:@core/zlib:minizip",
					"zoi:@main/openh264:dev",
					"zoi:@main/re2:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/declarative:dev",
					"zoi:@main/kde/qt6/positioning:dev",
					"zoi:@main/kde/qt6/tools:dev",
					"zoi:@main/kde/qt6/webchannel:dev",
					"zoi:@main/kde/qt6/websockets:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/alsa/lib",
					"zoi:@core/dbus",
					"zoi:@core/expat",
					"zoi:@core/ffmpeg:libs",
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/harfbuzz",
					"zoi:@core/icu",
					"zoi:@core/lcms2",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libpng",
					"zoi:@core/libtiff",
					"zoi:@core/libwebp",
					"zoi:@core/libxkbcommon",
					"zoi:@core/libxml2",
					"zoi:@core/libxslt",
					"zoi:@core/nspr",
					"zoi:@core/nss",
					"zoi:@core/openjpeg2",
					"zoi:@core/opus",
					"zoi:@core/snappy",
					"zoi:@core/systemd:libs",
					"zoi:@core/xorg/libx11",
					"zoi:@core/xorg/libxcb",
					"zoi:@core/xorg/libxcomposite",
					"zoi:@core/xorg/libxdamage",
					"zoi:@core/xorg/libxext",
					"zoi:@core/xorg/libxfixes",
					"zoi:@core/xorg/libxkbfile",
					"zoi:@core/xorg/libxrandr",
					"zoi:@core/xorg/libxtst",
					"zoi:@core/zlib",
					"zoi:@core/zlib:minizip",
					"zoi:@main/libglvnd",
					"zoi:@main/mesa",
					"zoi:@main/openh264",
					"zoi:@main/re2",
					"zoi:@main/kde/qt6/base",
					"zoi:@main/kde/qt6/declarative",
					"zoi:@main/kde/qt6/positioning",
					"zoi:@main/kde/qt6/webchannel",
					-- Chromium needs a font (Arch Linux's ttf-font)
					"zoi:@main/fonts/ttf-dejavu",
				},
				optional = {
					"zoi:@main/pipewire: WebRTC desktop sharing under Wayland",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/qt6/webengine",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/declarative:dev",
					"zoi:@main/kde/qt6/positioning:dev",
					"zoi:@main/kde/qt6/webchannel:dev",
				},
			},
		},
	},
})

local src = "qtwebengine-everywhere-src-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libQt6*.so",
	"usr/lib/libQt6*.prl",
	"usr/lib/cmake",
	"usr/lib/pkgconfig",
	"usr/lib/qt6/mkspecs",
	"usr/lib/qt6/metatypes",
	"usr/lib/qt6/modules",
}

function build()
	once.run("built", function()
		sh.run([[
			cmake -S "$SRC" -B build -G Ninja \
				-DCMAKE_MESSAGE_LOG_LEVEL=STATUS \
				-DCMAKE_TOOLCHAIN_FILE=/usr/lib/cmake/Qt6/qt.toolchain.cmake \
				-DFEATURE_webengine_system_ffmpeg=ON \
				-DFEATURE_webengine_system_icu=ON \
				-DFEATURE_webengine_system_re2=ON \
				-DFEATURE_webengine_system_openh264=ON \
				-DFEATURE_webengine_proprietary_codecs=ON \
				-DFEATURE_webengine_kerberos=ON \
				-DFEATURE_webengine_webrtc_pipewire=ON
		]], { SRC = src })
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

	for _, l in ipairs({ "GPL-3.0-only", "LGPL-3.0-only", "LicenseRef-Qt-Commercial", "Qt-GPL-exception-1.0" }) do
		zlicense(src .. "/LICENSES/" .. l .. ".txt")
	end
	zlicense(src .. "/src/3rdparty/chromium/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [=[
			lib="$ROOT/usr/lib"
			test -x "$lib/qt6/QtWebEngineProcess"
			test -f "$ROOT/usr/share/qt6/resources/qtwebengine_resources.pak"
			# The system libraries chosen at configure time are the ones linked
			# (and ICU's data is not bundled). Kerberos and PulseAudio are
			# opened at run time, not linked.
			needed=$(readelf -d "$lib"/libQt6WebEngineCore.so.6 | sed -n 's/.*Shared library: \[\(.*\)\]/\1/p')
			for so in libavcodec libavformat libicuuc libre2 libopenh264 libsnappy libminizip libnss3; do
				printf '%s\n' "$needed" | grep -q "^$so\.so" || { echo "missing $so"; exit 1; }
			done
			test ! -e "$ROOT/usr/share/qt6/resources/icudtl.dat"

			# The spellchecker's converter turns a hunspell dictionary into
			# a .bdic file.
			printf 'SET UTF-8\n' > t.aff
			printf '2\nhello\nworld\n' > t.dic
			conv=$(find "$lib/qt6" -name qwebengine_convert_dict -type f | head -n 1)
			LD_LIBRARY_PATH="$lib" "$conv" t.dic t.bdic
			test -s t.bdic

			# Qt PDF opens a one-page document offscreen (PDFium rebuilds the
			# missing cross-reference table).
			cat > t.pdf <<'EOF'
%PDF-1.4
1 0 obj <</Type/Catalog/Pages 2 0 R>> endobj
2 0 obj <</Type/Pages/Kids[3 0 R]/Count 1>> endobj
3 0 obj <</Type/Page/Parent 2 0 R/MediaBox[0 0 200 100]>> endobj
trailer <</Root 1 0 R>>
%%EOF
EOF
			cat > t.cc <<'EOF'
#include <QGuiApplication>
#include <QPdfDocument>
#include <cstdio>
int main(int argc, char **argv) {
	QGuiApplication app(argc, argv);
	QPdfDocument doc(&app);
	if (doc.load(QStringLiteral("t.pdf")) != QPdfDocument::Error::None)
		return 1;
	std::printf("%d\n", doc.pageCount());
}
EOF
			inc=$(dirname "$(find build -path '*/include/QtPdf/QPdfDocument' | head -n 1)")
			c++ -std=c++17 -fPIC t.cc -o t -I"$inc" -I"$(dirname "$inc")" \
				$(pkg-config --cflags Qt6Gui) -Lbuild/lib -lQt6Pdf $(pkg-config --libs Qt6Gui)
			test "$(QT_QPA_PLATFORM=offscreen LD_LIBRARY_PATH="$lib" ./t)" = "1"
			rm t.aff t.dic t.bdic t.pdf t.cc t
		]=],
		dev = [[
			test -f "$ROOT/usr/include/qt6/QtWebEngineCore/QWebEngineProfile"
			test -f "$ROOT/usr/include/qt6/QtPdf/QPdfDocument"
			test -f "$ROOT/usr/lib/cmake/Qt6WebEngineCore/Qt6WebEngineCoreConfig.cmake"
			test -f "$ROOT/usr/lib/cmake/Qt6Pdf/Qt6PdfConfig.cmake"
			test -L "$ROOT/usr/lib/libQt6WebEngineCore.so"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" Qt6WebEngineCore Qt6Pdf
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src })
	end
	return true
end
