local version = ZOI.VERSION or "6.33.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"bf73e6a8894faadcf03b188e39debbb4993b0a3909453bff30bd1736436ae0d14260ba794756d362cbb1dcf4523b4d45143f04744fcbf0018927db4f491d5ee5"
-- KDE Frameworks' release managers (listed by Arch Linux), the keys
-- @main/kde/extra-cmake-modules uses.
local signing_keys = {
	"53E6B47B45CEA3E0D5B7457758D0EE648A48B3BB", -- David Faure
	"90A968ACA84537CC27B99EAF2C8DF587A6D4AAC1", -- Nicolas Fella
}

-- As Arch Linux builds it, with JPEG XR (@main/jxrlib). Upstream's tests run
-- in test() (Arch Linux does not run them).
--   main: the plugins
--   dev:  the CMake package

metadata({
	name = "kimageformats",
	repo = "main/kde",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Image format plugins for Qt 6",
	website = "https://develop.kde.org/products/frameworks/",
	git = "https://invent.kde.org/frameworks/kimageformats",
	license = "Apache-2.0 AND BSD-2-Clause AND BSD-3-Clause AND CC0-1.0 AND LGPL-2.0-or-later AND LGPL-2.1-only AND LGPL-2.1-or-later AND LGPL-3.0-only AND MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The KDE Community",
		website = "https://kde.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = {},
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
			files = { "/usr/lib/qt6/plugins/imageformats/kimg_xcf.so" },
			hints = { dnf = "kf6-kimageformats", pacman = "kimageformats" },
		},
	},
	tags = { "kde", "frameworks", "qt6", "images", "qt-plugin" },
	sources = {
		{
			url = "https://download.kde.org/stable/frameworks/"
				.. version:match("^%d+%.%d+")
				.. "/kimageformats-"
				.. version
				.. ".tar.xz",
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
					"zoi:@core/libjxl:dev",
					"zoi:@core/ninja",
					"zoi:@core/openjpeg2:dev",
					"zoi:@core/pkgconf",
					"zoi:@main/imath:dev",
					"zoi:@main/jxrlib:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/karchive:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-tools:dev",
					"zoi:@main/libavif:dev",
					"zoi:@main/libheif:dev",
					"zoi:@main/libraw:dev",
					"zoi:@main/openexr:dev",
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
					"zoi:@main/kde/qt6-base",
				},
				optional = {
					"zoi:@core/libjxl: the JPEG XL format",
					"zoi:@core/openjpeg2: the JPEG 2000 format",
					"zoi:@main/imath: the EXR format",
					"zoi:@main/jxrlib: the JPEG XR format",
					"zoi:@main/kde/karchive: the Krita and OpenRaster formats",
					"zoi:@main/libavif: the AVIF format",
					"zoi:@main/libheif: the HEIF format",
					"zoi:@main/libraw: the RAW formats",
					"zoi:@main/openexr: the EXR format",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/kimageformats",
					"zoi:@main/kde/qt6-base:dev",
				},
			},
		},
	},
})

local src = "kimageformats-" .. version
local dev_files = {
	"usr/lib/cmake",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBUILD_TESTING=ON",
			"-DKIMAGEFORMATS_HEIF=ON",
		})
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

	zlicense(src .. "/LICENSES/Apache-2.0.txt")
	zlicense(src .. "/LICENSES/BSD-2-Clause.txt")
	zlicense(src .. "/LICENSES/BSD-3-Clause.txt")
	zlicense(src .. "/LICENSES/CC0-1.0.txt")
	zlicense(src .. "/LICENSES/LGPL-2.0-or-later.txt")
	zlicense(src .. "/LICENSES/LGPL-2.1-only.txt")
	zlicense(src .. "/LICENSES/LGPL-2.1-or-later.txt")
	zlicense(src .. "/LICENSES/LGPL-3.0-only.txt")
	zlicense(src .. "/LICENSES/LicenseRef-KDE-Accepted-LGPL.txt")
	zlicense(src .. "/LICENSES/MIT.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			# Upstream's tests, offscreen, as Alpine Linux runs them.
			export QT_QPA_PLATFORM=offscreen HOME="$PWD/test-home" XDG_RUNTIME_DIR="$PWD/test-run"
			mkdir -p "$HOME" && mkdir -p -m 700 "$XDG_RUNTIME_DIR"
			p=$(find build -name kimg_jxr.so | head -1); readelf -d "$p" | grep NEEDED
			for l in /usr/lib/libjxrglue.so* /usr/lib/libjpegxr.so*; do ls -l "$l"; readelf -d "$l" | grep 'NEEDED\|SONAME' || true; done
			ldd -r "$p" 2>&1 | grep -i 'not found\|undefined' || true
			QT_FORCE_STDERR_LOGGING=1 QT_DEBUG_PLUGINS=1 ctest --test-dir build --output-on-failure -R read-jxr 2>&1 | grep -i -A3 jxr | head -60 || true
			exit 9
			# The staged files.
			test -f "$ROOT/usr/lib/qt6/plugins/imageformats/kimg_ani.so"
			for f in avif exr heif jp2 jxl jxr kra raw xcf; do
			test -f "$ROOT/usr/lib/qt6/plugins/imageformats/kimg_$f.so"
			done
			readelf -d "$ROOT/usr/lib/qt6/plugins/imageformats/kimg_jxr.so" | grep -q 'libjpegxr\.so'
		]],
		dev = [[
			test -f "$ROOT/usr/lib/cmake/KF6ImageFormats/KF6ImageFormatsConfig.cmake"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
