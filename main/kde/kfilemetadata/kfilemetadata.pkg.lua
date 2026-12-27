local version = ZOI.VERSION or "6.33.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"afa362eb69bc8a8218ad2bed90076a0c6a67c4c92ad4d498b0976c5e3e284652d70d1dff96d8b315468dbce6951b42c9757382817dc86d426f8cf8c6bf55b8b7"
-- KDE Frameworks' release managers (listed by Arch Linux), the keys
-- @main/kde/extra-cmake-modules uses.
local signing_keys = {
	"53E6B47B45CEA3E0D5B7457758D0EE648A48B3BB", -- David Faure
	"90A968ACA84537CC27B99EAF2C8DF587A6D4AAC1", -- Nicolas Fella
}

-- As Arch Linux builds it, with the MOBI (@main/kde/kdegraphics-mobipocket)
-- and AppImage (@main/libappimage) extractors; as in Arch Linux, their
-- libraries are optional at run time (the extractor plugins load only when
-- the library is installed). Upstream's tests run in test() (Arch Linux does
-- not run them).
--   main: the library, plugins, tools and translations
--   dev:  headers, .so links and the CMake package

metadata({
	name = "kfilemetadata",
	repo = "main/kde",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "A library for extracting file metadata",
	website = "https://develop.kde.org/products/frameworks/",
	git = "https://invent.kde.org/frameworks/kfilemetadata",
	license = "BSD-3-Clause AND CC0-1.0 AND LGPL-2.1-only AND LGPL-2.1-or-later AND LGPL-3.0-only",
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
		main = { "kfilemetadata_dump6" },
		dev = {},
	},
	sub_provides = {
		main = {
			"libKF6FileMetaData.so",
		},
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
			libs = { "libKF6FileMetaData.so.3" },
			hints = { dnf = "kf6-kfilemetadata", pacman = "kfilemetadata" },
		},
	},
	tags = { "kde", "frameworks", "qt6", "metadata", "baloo" },
	sources = {
		{
			url = "https://download.kde.org/stable/frameworks/"
				.. version:match("^%d+%.%d+")
				.. "/kfilemetadata-"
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
					"zoi:@core/attr:dev",
					"zoi:@core/cmake",
					"zoi:@core/ffmpeg:dev",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@main/ebook-tools:dev",
					"zoi:@main/exiv2:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/karchive:dev",
					"zoi:@main/kde/kcodecs:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kdegraphics-mobipocket:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6-tools:dev",
					"zoi:@main/libappimage:dev",
					"zoi:@main/poppler:dev",
					"zoi:@main/poppler:qt6",
					"zoi:@main/taglib:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/ffmpeg:libs",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@main/ebook-tools",
					"zoi:@main/exiv2",
					"zoi:@main/kde/karchive",
					"zoi:@main/kde/kcodecs",
					"zoi:@main/kde/kconfig",
					"zoi:@main/kde/kcoreaddons",
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/qt6/base",
					"zoi:@main/poppler:qt6",
					"zoi:@main/taglib",
				},
				optional = {
					"zoi:@main/kde/kdegraphics-mobipocket: the MOBI extractor",
					"zoi:@main/libappimage: the AppImage extractor",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/karchive:dev",
					"zoi:@main/kde/kcodecs:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kfilemetadata",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/qt6/base:dev",
				},
			},
		},
	},
})

local src = "kfilemetadata-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libKF6*.so",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBUILD_TESTING=ON",
			-- libappimage's CMake package asks for a version before 3.5.
			"-DCMAKE_POLICY_VERSION_MINIMUM=3.5",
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

	zlicense(src .. "/LICENSES/BSD-3-Clause.txt")
	zlicense(src .. "/LICENSES/CC0-1.0.txt")
	zlicense(src .. "/LICENSES/LGPL-2.1-only.txt")
	zlicense(src .. "/LICENSES/LGPL-2.1-or-later.txt")
	zlicense(src .. "/LICENSES/LGPL-3.0-only.txt")
	zlicense(src .. "/LICENSES/LicenseRef-KDE-Accepted-LGPL.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			# Upstream's tests, the ones Alpine Linux runs.
			export QT_QPA_PLATFORM=offscreen HOME="$PWD/test-home" XDG_RUNTIME_DIR="$PWD/test-run"
			mkdir -p "$HOME" && mkdir -p -m 700 "$XDG_RUNTIME_DIR"
			skip='indexextractor|exiv2extractor|extractorcollection|extractorcoverage|fb2extractor|ffmpegextractor|kritaextractor|odfextractor|officeextractor|postscriptdscextractor|taglibextractor'
			# Root can write to read-only files, which testMissingPermision
			# checks for: the other functions of that test are run by name.
			if [ "$(id -u)" = 0 ]; then
				skip="$skip|usermetadatawriter"
				build/bin/usermetadatawritertest testMetadataSize testMetadataNameTooLong \
					test testDanglingSymlink testRemoveMetadata testMetadataFolder
			fi
			ctest --test-dir build --output-on-failure -j"$(nproc)" -E "($skip)test"
			# The staged files.
			test -e "$ROOT/usr/lib/libKF6FileMetaData.so.3"
			readelf -d "$ROOT/usr/lib/libKF6FileMetaData.so.3" | grep -q 'libQt6Core\.so\.6'
			test -x "$ROOT/usr/bin/kfilemetadata_dump6"
			test -f "$ROOT/usr/lib/qt6/plugins/kf6/kfilemetadata/kfilemetadata_csvextractor.so"
			test -f "$ROOT/usr/lib/qt6/plugins/kf6/kfilemetadata/kfilemetadata_mobiextractor.so"
			test -f "$ROOT/usr/lib/qt6/plugins/kf6/kfilemetadata/kfilemetadata_appimageextractor.so"
			readelf -d "$ROOT/usr/lib/qt6/plugins/kf6/kfilemetadata/kfilemetadata_appimageextractor.so" | grep -q 'libappimage'
			readelf -d "$ROOT/usr/lib/qt6/plugins/kf6/kfilemetadata/kfilemetadata_mobiextractor.so" | grep -q 'libQMobipocket6'
			test -f "$ROOT/usr/lib/qt6/plugins/kf6/kfilemetadata/writers/kfilemetadata_taglibwriter.so"
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/KF6/KFileMetaData/kfilemetadata/embeddedimagedata.h"
			test -f "$ROOT/usr/lib/cmake/KF6FileMetaData/KF6FileMetaDataConfig.cmake"
			test -L "$ROOT/usr/lib/libKF6FileMetaData.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
