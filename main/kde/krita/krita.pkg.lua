local version = ZOI.VERSION or "6.0.5.1"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The Krita Foundation's release tarball (6.0.5.1, the source release of
-- Krita 6.0.5); the hash is the one download.kde.org publishes for it
-- (its .sha256), and the release is checked against its signature, made
-- with Dmitry Kazakov's key. Arch Linux's and Fedora's hashes are for the
-- earlier krita-6.0.5.tar.xz, which the release directory no longer
-- carries.
local sha256 = "1b51add796777b2821de7bab5877aba098ae3eaff78165f7d3f7853a2ee3ef7d"
-- Krita's release keys (listed by Arch Linux; its third, Boudewijn
-- Rempt's 05D00A8B73A686789E0A156858B9596C722EA3BD, is bound only with SHA-1
-- self-signatures, which Zoi's verifier rejects, and signs nothing here).
local signing_keys = {
	"E9FB29E74ADEACC5E3035B8AB69EB4CF7468332F", -- Dmitry Kazakov (main key)
	"064182440C674D9F8D0F6F8B4DA79EDA231C852B", -- Stichting Krita Foundation
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"Apache-2.0",
	"BSD-2-Clause",
	"BSD-3-Clause",
	"BSL-1.0",
	"CC0-1.0",
	"GPL-2.0-only",
	"GPL-2.0-or-later",
	"GPL-3.0-only",
	"GPL-3.0-or-later",
	"ICS",
	"LGPL-2.0-only",
	"LGPL-2.0-or-later",
	"LGPL-2.1-only",
	"LGPL-2.1-or-later",
	"LGPL-3.0-only",
	"LGPL-3.0-or-later",
	"LicenseRef-KDE-Accepted-GPL",
	"LicenseRef-KDE-Accepted-LGPL",
	"LicenseRef-KFQF-Accepted-GPL",
	"LicenseRef-Qt-Commercial",
	"MIT",
}

-- Krita, the digital painting application, as Arch Linux builds it: Qt 6
-- (ALLOW_UNSTABLE=QT6, BUILD_WITH_QT6) with KF6, the Wayland platform
-- integration (per-surface colour management) and X11 input, OpenColorIO
-- (@main/opencolorio) colour management, lcms2, Eigen, xsimd, immer, zug
-- and lager (@main/*), GSL, FFTW, Boost, QuaZip (@main/kde/quazip), MLT
-- (@main/mlt) with SDL 2 for animation audio, and every file format and
-- engine: OpenEXR, TIFF, JPEG (libjpeg-turbo), PNG, GIF, WebP, HEIF/AVIF
-- (libheif), JPEG XL (libjxl), JPEG 2000 (OpenJPEG), PDF (Poppler's Qt 6
-- binding), camera RAW (libkdcraw), SeExpr layers (@main/kde/kseexpr),
-- MyPaint brushes (@main/libmypaint), and the Python scripting plugins
-- (SIP and PyQt6; Arch Linux's prepare() raises SIPMacros' ABI to 13.8,
-- which upstream now selects itself), with the Qt Designer plugins.
-- The G'MIC filter plugin is a separate package, as Arch Linux's
-- krita-plugin-gmic (@main/kde/krita-plugin-gmic, optional). Upstream's
-- tests are off, as Arch Linux (thousands of slow GUI tests); test()
-- checks the staged program, plugins and Python module.
-- Arch Linux lists the libraries only plugins load (libheif, libjxl,
-- libmypaint, Poppler, KSeExpr, PyQt6) as optional; built here, they are
-- linked by those plugins, so they are listed as optional likewise.

metadata({
	name = "krita",
	repo = "main/kde",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Edit and paint images",
	website = "https://krita.org",
	git = "https://invent.kde.org/graphics/krita",
	license = "GPL-3.0-or-later AND GPL-2.0-or-later AND LGPL-2.1-or-later AND LGPL-2.0-or-later AND BSD-2-Clause AND BSD-3-Clause AND MIT AND Apache-2.0 AND BSL-1.0 AND ISC AND CC0-1.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Krita team (Stichting Krita Foundation and the KDE Community)",
		website = "https://krita.org",
	},
	bins = { "krita", "krita_version", "kritarunner" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	ci = {
		-- one of the largest Qt applications
		tags = {
			["linux-amd64"] = "saas-linux-2xlarge-amd64",
			linux = "saas-linux-2xlarge-amd64",
		},
		timeout = "5h",
	},
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "krita" },
		hints = { dnf = "krita", pacman = "krita" },
	},
	tags = { "kde", "painting", "graphics", "drawing", "desktop" },
	sources = {
		{
			url = "https://download.kde.org/stable/krita/6.0.5/krita-" .. version .. ".tar.xz",
			sha256 = sha256,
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
					"zoi:@core/fftw:dev",
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					"zoi:@core/fribidi:dev",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/giflib:dev",
					"zoi:@core/harfbuzz",
					"zoi:@core/lcms2:dev",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libjxl:dev",
					"zoi:@core/libpng",
					"zoi:@core/libtiff:dev",
					"zoi:@core/libunibreak:dev",
					"zoi:@core/libwebp:dev",
					"zoi:@core/libxkbcommon",
					"zoi:@core/ninja",
					"zoi:@core/openjpeg2:dev",
					-- OpenJPEG's CMake package stops without its tools
					"zoi:@core/openjpeg2:tools",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/sdl2-compat:dev",
					"zoi:@core/wayland",
					"zoi:@core/wayland-protocols",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxi:dev",
					"zoi:@core/zlib",
					"zoi:@main/boost:dev",
					"zoi:@main/eigen",
					"zoi:@main/exiv2:dev",
					"zoi:@main/gsl:dev",
					"zoi:@main/imath:dev",
					"zoi:@main/immer",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kcolorscheme:dev",
					"zoi:@main/kde/kcompletion:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kcrash:dev",
					"zoi:@main/kde/kguiaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kitemviews:dev",
					"zoi:@main/kde/kseexpr:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/libkdcraw:dev",
					"zoi:@main/kde/qt6-5compat:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-declarative:dev",
					"zoi:@main/kde/qt6-svg:dev",
					"zoi:@main/kde/qt6-tools:dev",
					"zoi:@main/kde/qt6-wayland:dev",
					"zoi:@main/kde/quazip:dev",
					"zoi:@main/lager",
					"zoi:@main/libglvnd",
					"zoi:@main/libheif:dev",
					"zoi:@main/libmypaint:dev",
					"zoi:@main/mlt:dev",
					"zoi:@main/opencolorio:dev",
					"zoi:@main/openexr:dev",
					"zoi:@main/poppler:dev",
					"zoi:@main/poppler:qt6",
					"zoi:@main/python/pyqt-builder",
					"zoi:@main/python/pyqt6",
					"zoi:@main/python/pyqt6-sip",
					"zoi:@main/python/sip",
					"zoi:@main/xsimd",
					"zoi:@main/zug",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/ffmpeg",
			"zoi:@core/fftw:libs",
			"zoi:@core/fontconfig",
			"zoi:@core/freetype2",
			"zoi:@core/fribidi",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/giflib",
			"zoi:@core/glibc",
			"zoi:@core/harfbuzz",
			"zoi:@core/lcms2",
			"zoi:@core/libjpeg-turbo",
			"zoi:@core/libpng",
			"zoi:@core/libtiff",
			"zoi:@core/libunibreak",
			"zoi:@core/libwebp",
			"zoi:@core/libxkbcommon",
			"zoi:@core/openjpeg2",
			"zoi:@core/sdl2-compat",
			"zoi:@core/wayland",
			"zoi:@core/xorg/libx11",
			"zoi:@core/xorg/libxi",
			"zoi:@core/zlib",
			"zoi:@main/exiv2",
			"zoi:@main/gsl",
			"zoi:@main/imath",
			"zoi:@main/kde/kcolorscheme",
			"zoi:@main/kde/kcompletion",
			"zoi:@main/kde/kconfig",
			"zoi:@main/kde/kcoreaddons",
			"zoi:@main/kde/kcrash",
			"zoi:@main/kde/kguiaddons",
			"zoi:@main/kde/ki18n",
			"zoi:@main/kde/kitemviews",
			"zoi:@main/kde/kwidgetsaddons",
			"zoi:@main/kde/libkdcraw",
			"zoi:@main/kde/qt6-5compat",
			"zoi:@main/kde/qt6-base",
			"zoi:@main/kde/qt6-declarative",
			"zoi:@main/kde/qt6-svg",
			"zoi:@main/kde/qt6-wayland",
			"zoi:@main/kde/quazip",
			"zoi:@main/libglvnd",
			"zoi:@main/mlt",
			"zoi:@main/opencolorio",
			"zoi:@main/openexr",
		},
		optional = {
			"zoi:@core/libjxl: JPEG XL import and export",
			"zoi:@core/python: the Python plugins",
			"zoi:@main/kde/kimageformats: PSD and more formats through Qt",
			"zoi:@main/kde/krita-plugin-gmic: the G'MIC filters",
			"zoi:@main/kde/kseexpr: the SeExpr generator layer",
			"zoi:@main/libheif: HEIF and AVIF import and export",
			"zoi:@main/libmypaint: MyPaint brushes",
			"zoi:@main/poppler:qt6: PDF import",
			"zoi:@main/python/pyqt6: the Python plugins",
		},
	},
})

local src = "krita-" .. version

function build()
	once.run("built", function()
		-- As Arch Linux: SIP's ABI 13.8 for PyQt6 (a no-op where upstream
		-- already picks it).
		sh.run([[sed -e 's|"13.0"|"13.8"|' -i "$SRC/cmake/modules/SIPMacros.cmake"]], { SRC = src })
		cmake.configure(src, "build", {
			-- As Arch Linux: helpers in /usr/lib, not /usr/libexec.
			"-DCMAKE_INSTALL_LIBEXECDIR=lib",
			"-DBUILD_WITH_QT6=ON",
			"-DALLOW_UNSTABLE=QT6",
			"-DBUILD_KRITA_QT_DESIGNER_PLUGINS=ON",
			"-DBUILD_TESTING=OFF",
		})
		cmake.build("build")
	end)
end

function package()
	cmake.install("build")
	for _, l in ipairs(licenses) do
		zlicense(src .. "/LICENSES/" .. l .. ".txt")
	end
end

function test()
	-- The staged program, its file format and engine plugins (each
	-- optional feature built), the Python module and the data.
	sh.run(
		[[
		test -x "$ROOT/usr/bin/krita"
		readelf -d "$ROOT/usr/lib/libkritaui.so."* | grep -q 'libOpenColorIO\|libkritaglobal'
		p="$ROOT/usr/lib/kritaplugins"
		for plugin in kritaexrimport kritaheifimport kritajxlimport kritapdfimport kritawebpimport \
			kritajp2import kritatiffimport kritagifimport kritaseexprgenerator kritamypaintop \
			krita_raw_import kritapykrita; do
			test -f "$p/$plugin.so"
		done
		readelf -d "$p/kritamypaintop.so" | grep -q 'libmypaint'
		readelf -d "$p/kritaheifimport.so" | grep -q 'libheif'
		test -f "$ROOT/usr/lib/krita-python-libs/PyKrita/krita.so"
		test -f "$ROOT/usr/share/applications/org.kde.krita.desktop"
		grep -qF "$VER" "$ROOT/usr/share/metainfo/org.kde.krita.appdata.xml" || \
			grep -qF "${VER%.*}" "$ROOT/usr/share/metainfo/org.kde.krita.appdata.xml"
	]],
		{ VER = version }
	)
	return true
end
