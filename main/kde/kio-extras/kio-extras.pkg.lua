local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"09e3c0cc0d60029606ad606f8aa9f769cca58448cfc876910fb056a7757fef4b6dc916097d7860d612ad0d1f6bfddd21b000969f345dbc9f91fbae81114ed86d"
-- KDE Gear's release managers (listed by Arch Linux), the keys
-- @main/kde/kaccounts-integration uses.
local signing_keys = {
	"CA262C6C83DE4D2FB28A332A3A6A4DB839EAA6D7", -- Albert Astals Cid
	"F23275E4BF10AFC1DF6914A6DBD2CE893E2D1C87", -- Christoph Feck
	"D81C0CB38EB725EF6691C385BB463350D6EF31EF", -- Heiko Becker
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"BSD-2-Clause",
	"BSD-3-Clause",
	"CC0-1.0",
	"GPL-2.0-only",
	"GPL-2.0-or-later",
	"GPL-3.0-only",
	"GPL-3.0-or-later",
	"LGPL-2.0-only",
	"LGPL-2.0-or-later",
	"LGPL-2.1-only",
	"LGPL-2.1-or-later",
	"LGPL-3.0-only",
	"LicenseRef-KDE-Accepted-GPL",
	"LicenseRef-KDE-Accepted-LGPL",
	"MIT",
}

-- KIO's extra workers, thumbnailers and settings modules, as Arch Linux
-- builds them: SFTP (libssh), SMB with WS-Discovery and DNS-SD
-- (libsmbclient, @main/kde/kdsoap-ws-discovery-client), MTP (@main/libmtp),
-- AFC (libimobiledevice), NFS (libtirpc), man (gperf), fish, info,
-- recentlyused and activities (Plasma Activities), filenamesearch, the
-- archive library, the proxy/trash/web shortcuts settings and the
-- thumbnailers (AppImage through @main/libappimage, EXR, audio covers
-- through TagLib, and more). As in Arch Linux, the libraries only some
-- plugins link (libappimage, OpenEXR, TagLib, Plasma Activities Stats) and
-- Perl are optional. Arch Linux's ripgrep-all dependency (content search in
-- filenamesearch:/) is not packaged: that search falls back to plain grep.
-- Upstream's tests run in test() on Qt's offscreen platform, as Alpine
-- Linux's check() runs them (Arch Linux builds without them); the ones
-- matching
-- testkioarchive|thumbnailtest|ActivityBasicTest|filenamesearchtest are
-- left out, as Alpine Linux leaves them out.
--   main: the workers, thumbnailers, settings modules, helpers and data
--   dev:  the archive worker base headers and CMake package

metadata({
	name = "kio-extras",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Additional components to increase the functionality of KIO",
	website = "https://invent.kde.org/network/kio-extras",
	git = "https://invent.kde.org/network/kio-extras",
	license = "BSD-2-Clause AND BSD-3-Clause AND CC0-1.0 AND GPL-2.0-only AND GPL-2.0-or-later AND GPL-3.0-only AND GPL-3.0-or-later AND LGPL-2.0-only AND LGPL-2.0-or-later AND LGPL-2.1-only AND LGPL-2.1-or-later AND LGPL-3.0-only AND LicenseRef-KDE-Accepted-GPL AND LicenseRef-KDE-Accepted-LGPL AND MIT",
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
		main = { "libkioarchive6.so" },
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
			libs = { "libkioarchive6.so.6" },
			hints = { dnf = "kio-extras", pacman = "kio-extras" },
		},
	},
	tags = { "kde", "kio", "filesystem", "network", "thumbnails" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/kio-extras-"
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
					"zoi:@core/dbus",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/gperf",
					"zoi:@core/libssh",
					"zoi:@core/libtirpc",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/xorg/libxcursor:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/karchive:dev",
					"zoi:@main/kde/kcmutils:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kdbusaddons:dev",
					"zoi:@main/kde/kdnssd:dev",
					"zoi:@main/kde/kdoctools:dev",
					"zoi:@main/kde/kdsoap-ws-discovery-client:dev",
					"zoi:@main/kde/kdsoap:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/knotifications:dev",
					"zoi:@main/kde/kservice:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/libkexiv2:dev",
					"zoi:@main/kde/plasma-activities-stats:dev",
					"zoi:@main/kde/plasma-activities:dev",
					"zoi:@main/kde/qcoro:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-declarative:dev",
					"zoi:@main/kde/qt6-svg:dev",
					"zoi:@main/kde/qt6-tools:dev",
					"zoi:@main/kde/solid:dev",
					"zoi:@main/kde/syntax-highlighting:dev",
					"zoi:@main/libappimage:dev",
					"zoi:@main/libimobiledevice:dev",
					"zoi:@main/libmtp:dev",
					"zoi:@main/libplist:dev",
					"zoi:@main/libproxy:dev",
					"zoi:@main/openexr:dev",
					"zoi:@main/samba:smbclient",
					"zoi:@main/taglib:dev",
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
					"zoi:@core/libssh",
					"zoi:@core/libtirpc",
					"zoi:@core/xorg/libxcursor",
					"zoi:@main/kde/karchive",
					"zoi:@main/kde/kcmutils",
					"zoi:@main/kde/kconfig",
					"zoi:@main/kde/kcoreaddons",
					"zoi:@main/kde/kdbusaddons",
					"zoi:@main/kde/kdnssd",
					"zoi:@main/kde/kdsoap",
					"zoi:@main/kde/kdsoap-ws-discovery-client",
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/kio",
					"zoi:@main/kde/knotifications",
					"zoi:@main/kde/kservice",
					"zoi:@main/kde/kwidgetsaddons",
					"zoi:@main/kde/libkexiv2",
					"zoi:@main/kde/plasma-activities",
					"zoi:@main/kde/qt6-base",
					"zoi:@main/kde/qt6-declarative",
					"zoi:@main/kde/qt6-svg",
					"zoi:@main/kde/solid",
					"zoi:@main/kde/syntax-highlighting",
					"zoi:@main/libimobiledevice",
					"zoi:@main/libmtp",
					"zoi:@main/libplist",
					"zoi:@main/libproxy",
					"zoi:@main/samba:smbclient",
				},
				optional = {
					"zoi:@core/perl: the info worker",
					"zoi:@main/libappimage: AppImage thumbnails",
					"zoi:@main/openexr: EXR thumbnails",
					"zoi:@main/taglib: audio file thumbnails",
					"zoi:@main/kde/plasma-activities-stats: the recentlyused worker",
					"zoi:@main/kde/kimageformats: thumbnails for more image formats",
					"zoi:@main/kde/qt6-imageformats: thumbnails for more image formats",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/karchive:dev",
					"zoi:@main/kde/kio-extras",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/qt6-base:dev",
				},
			},
		},
	},
})

local src = "kio-extras-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			-- As Arch Linux: helpers in /usr/lib, not /usr/libexec.
			"-DCMAKE_INSTALL_LIBEXECDIR=lib",
			"-DBUILD_TESTING=ON",
			-- libappimage's CMake package asks for a version before 3.5.
			"-DCMAKE_POLICY_VERSION_MINIMUM=3.5",
			-- As Arch Linux passes it (a leftover: the AppImage thumbnailer links
			-- libappimage's CMake target either way).
			"-DLIBAPPIMAGE_LIBRARIES=libappimage.so",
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

	for _, l in ipairs(licenses) do
		zlicense(src .. "/LICENSES/" .. l .. ".txt")
	end
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "main" then
		-- Upstream's tests, on Qt's offscreen platform with a private home
		-- and runtime directory.
		sh.run([[
			rm -rf test-home && mkdir -p test-home/run && chmod 0700 test-home/run
			HOME="$PWD/test-home" XDG_RUNTIME_DIR="$PWD/test-home/run" QT_QPA_PLATFORM=offscreen \
				dbus-run-session -- ctest --test-dir build --output-on-failure -E 'testkioarchive|thumbnailtest|ActivityBasicTest|filenamesearchtest'
		]])
	end
	local checks = {
		main = [[
			test -e "$ROOT/usr/lib/libkioarchive6.so.6"
			test -f "$ROOT/usr/lib/qt6/plugins/kf6/kio/sftp.so"
			readelf -d "$ROOT/usr/lib/qt6/plugins/kf6/kio/sftp.so" | grep -q 'libssh'
			test -f "$ROOT/usr/lib/qt6/plugins/kf6/kio/smb.so"
			readelf -d "$ROOT/usr/lib/qt6/plugins/kf6/kio/smb.so" | grep -q 'libsmbclient'
			test -f "$ROOT/usr/lib/qt6/plugins/kf6/kio/mtp.so"
			test -f "$ROOT/usr/lib/qt6/plugins/kf6/kio/afc.so"
			test -f "$ROOT/usr/lib/qt6/plugins/kf6/kio/nfs.so"
			test -f "$ROOT/usr/lib/qt6/plugins/kf6/kio/man.so"
			test -f "$ROOT/usr/lib/qt6/plugins/kf6/kio/recentlyused.so"
			test -f "$ROOT/usr/lib/qt6/plugins/kf6/thumbcreator/appimagethumbnail.so"
			readelf -d "$ROOT/usr/lib/qt6/plugins/kf6/thumbcreator/appimagethumbnail.so" | grep -q 'libappimage'
			test -f "$ROOT/usr/lib/qt6/plugins/kf6/thumbcreator/exrthumbnail.so"
			test -f "$ROOT/usr/lib/qt6/plugins/kf6/thumbcreator/audiothumbnail.so"
			test -x "$ROOT/usr/lib/kf6/smbnotifier"
			test -f "$ROOT/usr/share/applications/kcm_trash.desktop"
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/KioArchive6/kio_archivebase.h"
			test -f "$ROOT/usr/lib/cmake/KioArchive6/KioArchive6Config.cmake"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
