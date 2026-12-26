local version = ZOI.VERSION or "6.33.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"b74cfbe5de5db832079c0822f538ec0b0d7f93058859ce30b711fef249d19862d3dacc87ebace39d642006eae01227eabe8abc42ede267dfbf24e1cab74039e9"
-- KDE Frameworks' release managers (listed by Arch Linux), the keys
-- @main/kde/extra-cmake-modules uses.
local signing_keys = {
	"53E6B47B45CEA3E0D5B7457758D0EE648A48B3BB", -- David Faure
	"90A968ACA84537CC27B99EAF2C8DF587A6D4AAC1", -- Nicolas Fella
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"BSD-2-Clause",
	"BSD-3-Clause",
	"CC0-1.0",
	"GPL-2.0-only",
	"GPL-2.0-or-later",
	"GPL-3.0-only",
	"LGPL-2.0-only",
	"LGPL-2.0-or-later",
	"LGPL-2.1-only",
	"LGPL-2.1-or-later",
	"LGPL-3.0-only",
	"LicenseRef-KDE-Accepted-GPL",
	"LicenseRef-KDE-Accepted-LGPL",
}

-- KIO, KDE's network-transparent file access, as Arch Linux builds it: the
-- core, GUI, widgets and file dialog libraries, kiod6 and its modules
-- (password server, SSL daemon, kioexec), the file, FTP, HTTP, trash,
-- remote and help workers (help through kdoctools' stylesheets, libxml2
-- and libxslt), the URI filters and web shortcuts, with ACL support and
-- libmount. Its tests need network services and a session (Alpine Linux
-- does not run them either), so the staged files are checked instead.
-- One patch of our own: an AppImage opens in the application registered for
-- AppImages (@main/appmanager), if there is one, instead of being run.
--   main: the libraries, programs, plugins and data
--   dev:  the headers, .so links, CMake package and KDevelop templates

metadata({
	name = "kio",
	repo = "main/kde",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Resource and network access abstraction",
	website = "https://develop.kde.org/products/frameworks/",
	git = "https://invent.kde.org/frameworks/kio",
	license = "BSD-2-Clause AND BSD-3-Clause AND CC0-1.0 AND GPL-2.0-only AND GPL-2.0-or-later AND GPL-3.0-only AND LGPL-2.0-only AND LGPL-2.0-or-later AND LGPL-2.1-only AND LGPL-2.1-or-later AND LGPL-3.0-only AND LicenseRef-KDE-Accepted-GPL AND LicenseRef-KDE-Accepted-LGPL",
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
		main = { "ktelnetservice6", "ktrash6" },
		dev = {},
	},
	sub_provides = {
		main = {
			"libKF6KIOCore.so",
			"libKF6KIOFileWidgets.so",
			"libKF6KIOGui.so",
			"libKF6KIOWidgets.so",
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
			libs = { "libKF6KIOCore.so.6" },
			hints = { dnf = "kf6-kio-core", pacman = "kio" },
		},
	},
	tags = { "kde", "kf6", "frameworks", "qt", "library", "filesystem", "network", "io" },
	sources = {
		{
			url = "https://download.kde.org/stable/frameworks/"
				.. version:match("^%d+%.%d+")
				.. "/kio-"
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
					"zoi:@core/acl:dev",
					"zoi:@core/cmake",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/libxml2",
					"zoi:@core/libxslt",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/util-linux:libs",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/karchive:dev",
					"zoi:@main/kde/kbookmarks:dev",
					"zoi:@main/kde/kcolorscheme:dev",
					"zoi:@main/kde/kcompletion:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kcrash:dev",
					"zoi:@main/kde/kdbusaddons:dev",
					"zoi:@main/kde/kded:dev",
					"zoi:@main/kde/kdoctools:dev",
					"zoi:@main/kde/kguiaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kiconthemes:dev",
					"zoi:@main/kde/kitemviews:dev",
					"zoi:@main/kde/kjobwidgets:dev",
					"zoi:@main/kde/kservice:dev",
					"zoi:@main/kde/kwallet:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kwindowsystem:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/tools:dev",
					"zoi:@main/kde/solid:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/acl:libs",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/libxml2",
					"zoi:@core/libxslt",
					"zoi:@core/util-linux:libs",
					"zoi:@main/kde/karchive",
					"zoi:@main/kde/kbookmarks",
					"zoi:@main/kde/kcolorscheme",
					"zoi:@main/kde/kcompletion",
					"zoi:@main/kde/kconfig",
					"zoi:@main/kde/kcoreaddons",
					"zoi:@main/kde/kcrash",
					"zoi:@main/kde/kdbusaddons",
					"zoi:@main/kde/kdoctools",
					"zoi:@main/kde/kguiaddons",
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/kiconthemes",
					"zoi:@main/kde/kitemviews",
					"zoi:@main/kde/kjobwidgets",
					"zoi:@main/kde/kservice",
					"zoi:@main/kde/kwallet",
					"zoi:@main/kde/kwidgetsaddons",
					"zoi:@main/kde/kwindowsystem",
					"zoi:@main/kde/qt6/base",
					"zoi:@main/kde/solid",
				},
				optional = {
					"zoi:@main/kde/kded: proxy management and cookie storage",
					"zoi:@main/switcheroo-control: hybrid GPU support",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/karchive:dev",
					"zoi:@main/kde/kbookmarks:dev",
					"zoi:@main/kde/kcolorscheme:dev",
					"zoi:@main/kde/kcompletion:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kcrash:dev",
					"zoi:@main/kde/kdbusaddons:dev",
					"zoi:@main/kde/kdoctools:dev",
					"zoi:@main/kde/kguiaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kiconthemes:dev",
					"zoi:@main/kde/kio",
					"zoi:@main/kde/kitemviews:dev",
					"zoi:@main/kde/kjobwidgets:dev",
					"zoi:@main/kde/kservice:dev",
					"zoi:@main/kde/kwallet:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kwindowsystem:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/solid:dev",
				},
			},
		},
	},
})

local src = "kio-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libKF6*.so",
	"usr/share/kdevappwizard",
}

function prepare()
	sh.run([[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/appimage-preferred-app.patch"]], { SRC = src })
end

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			-- As Arch Linux: helpers in /usr/lib/kf6, not /usr/libexec/kf6.
			"-DCMAKE_INSTALL_LIBEXECDIR=lib",
			"-DBUILD_TESTING=OFF",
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
	local checks = {
		main = [[
			test -e "$ROOT/usr/lib/libKF6KIOCore.so.6"
			test -e "$ROOT/usr/lib/libKF6KIOFileWidgets.so.6"
			test -e "$ROOT/usr/lib/libKF6KIOGui.so.6"
			test -e "$ROOT/usr/lib/libKF6KIOWidgets.so.6"
			readelf -d "$ROOT/usr/lib/libKF6KIOCore.so.6" | grep -q 'libmount'
			test -x "$ROOT/usr/bin/ktelnetservice6"
			test -x "$ROOT/usr/bin/ktrash6"
			test -x "$ROOT/usr/lib/kf6/kiod6"
			test -x "$ROOT/usr/lib/kf6/kioexec"
			test -x "$ROOT/usr/lib/kf6/kioworker"
			test -f "$ROOT/usr/lib/qt6/plugins/kf6/kded/remotenotifier.so"
			test -f "$ROOT/usr/lib/qt6/plugins/kf6/kded/trashdirnotify.so"
			test -f "$ROOT/usr/lib/qt6/plugins/kf6/kio/kio_file.so"
			test -f "$ROOT/usr/lib/qt6/plugins/designer/kio6widgets.so"
			test ! -e "$ROOT/usr/lib/libKF6KIOCore.so"
		]],
		dev = [[
			test -d "$ROOT/usr/include/KF6/KIO"
			test -d "$ROOT/usr/include/KF6/KIOCore"
			test -d "$ROOT/usr/include/KF6/KIOFileWidgets"
			test -d "$ROOT/usr/include/KF6/KIOGui"
			test -d "$ROOT/usr/include/KF6/KIOWidgets"
			grep -q "$VER" "$ROOT/usr/lib/cmake/KF6KIO/KF6KIOConfigVersion.cmake"
			test -L "$ROOT/usr/lib/libKF6KIOCore.so"
			test -L "$ROOT/usr/lib/libKF6KIOFileWidgets.so"
			test -L "$ROOT/usr/lib/libKF6KIOGui.so"
			test -L "$ROOT/usr/lib/libKF6KIOWidgets.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
