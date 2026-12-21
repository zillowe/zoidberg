local version = ZOI.VERSION or "2.9.0"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists (Nikita Melnichenko's is Arch Linux's copy, A. Bikadorov's
-- keys.openpgp.org's).
local sha512 =
	"9f0fd1f1d85accdd2df46cda128f30660fcd6d8601a889fb003f1d959221ea5c850c3e523e6163cbf30997f7df607051030cb2bca076eedb895c1fc336c338ce"
local signing_keys = {
	"3381929FB59A539333042D57AD596556DFF2501F", -- Nikita Melnichenko
	"03D30A1182C9000A769666A250DA16FAE2CC4E5B", -- A. Bikadorov
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"LICENSES/GFDL-1.1-or-later.txt",
	"LICENSES/GPL-2.0-or-later.txt",
}

-- Krusader, the twin-panel (commander style) file manager, as Arch Linux builds
-- it. The archivers and comparison tools it can drive are optional (unace,
-- which is not free software, in extra: an optional dependency only).
-- Not packaged: unarj (arj extracts ARJ archives too) and KRename, whose
-- only release (5.0.2) needs KDE Frameworks 5. Upstream's tests are not
-- built: Arch Linux builds without them; test() checks the staged files.

metadata({
	name = "krusader",
	repo = "main/kde",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Advanced twin panel (commander style) file manager",
	website = "https://krusader.org/",
	git = "https://invent.kde.org/utilities/krusader",
	license = "GFDL-1.1-or-later AND GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The KDE Community",
		website = "https://kde.org/",
	},
	bins = {
		"krusader",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		files = { "/usr/bin/krusader" },
		hints = { dnf = "krusader", pacman = "krusader" },
	},
	tags = { "kde", "qt6", "application", "file-manager" },
	sources = {
		{
			url = "https://download.kde.org/stable/krusader/"
				.. version
				.. "/krusader-"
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
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/zlib",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/karchive:dev",
					"zoi:@main/kde/kbookmarks:dev",
					"zoi:@main/kde/kcodecs:dev",
					"zoi:@main/kde/kcolorscheme:dev",
					"zoi:@main/kde/kcompletion:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kconfigwidgets:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kcrash:dev",
					"zoi:@main/kde/kdoctools:dev",
					"zoi:@main/kde/kglobalaccel:dev",
					"zoi:@main/kde/kguiaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kiconthemes:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kitemviews:dev",
					"zoi:@main/kde/kjobwidgets:dev",
					"zoi:@main/kde/kparts:dev",
					"zoi:@main/kde/kservice:dev",
					"zoi:@main/kde/kstatusnotifieritem:dev",
					"zoi:@main/kde/ktextwidgets:dev",
					"zoi:@main/kde/kwallet:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kwindowsystem:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/qt6-5compat:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-tools:dev",
					"zoi:@main/kde/solid:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/acl:libs",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/zlib",
			"zoi:@main/kde/karchive",
			"zoi:@main/kde/kbookmarks",
			"zoi:@main/kde/kcodecs",
			"zoi:@main/kde/kcolorscheme",
			"zoi:@main/kde/kcompletion",
			"zoi:@main/kde/kconfig",
			"zoi:@main/kde/kconfigwidgets",
			"zoi:@main/kde/kcoreaddons",
			"zoi:@main/kde/kcrash",
			"zoi:@main/kde/kglobalaccel",
			"zoi:@main/kde/kguiaddons",
			"zoi:@main/kde/ki18n",
			"zoi:@main/kde/kiconthemes",
			"zoi:@main/kde/kio",
			"zoi:@main/kde/kitemviews",
			"zoi:@main/kde/kjobwidgets",
			"zoi:@main/kde/kparts",
			"zoi:@main/kde/kservice",
			"zoi:@main/kde/kstatusnotifieritem",
			"zoi:@main/kde/ktextwidgets",
			"zoi:@main/kde/kwallet",
			"zoi:@main/kde/kwidgetsaddons",
			"zoi:@main/kde/kwindowsystem",
			"zoi:@main/kde/kxmlgui",
			"zoi:@main/kde/qt6-5compat",
			"zoi:@main/kde/qt6-base",
			"zoi:@main/kde/solid",
		},
		optional = {
			"zoi:@core/cpio: cpio archive support",
			"zoi:@core/unzip: ZIP decompression support",
			"zoi:@core/xz: LZMA and XZ archive support",
			"zoi:@extra/unace: ACE decompression support",
			"zoi:@extra/unrar: RAR decompression support",
			"zoi:@main/7zip: 7z archive support",
			"zoi:@main/arj: ARJ archive support",
			"zoi:@main/kde/kde-cli-tools: manage file associations, root mode",
			"zoi:@main/kde/kdiff3: file contents comparison",
			"zoi:@main/kde/keditbookmarks: Manage Bookmarks functionality",
			"zoi:@main/kde/kompare: file contents comparison",
			"zoi:@main/kde/konsole: terminal",
			"zoi:@main/kde/ktexteditor: file editing support",
			"zoi:@main/lhasa: LHA archive support",
			"zoi:@main/zip: ZIP archive support",
		},
	},
})

local src = "krusader-" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBUILD_TESTING=OFF",
			-- As Arch Linux: where @main/kde/kdesu installs its helper, for
			-- root mode.
			"-DKDESU_PATH=/usr/lib/kf6/kdesu",
		})
		cmake.build("build")
	end)
end

function package(args)
	cmake.install("build")

	for _, l in ipairs(licenses) do
		zlicense(src .. "/" .. l)
	end
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			test -x "$ROOT/usr/bin/krusader"
			test -f "$ROOT/usr/lib/qt6/plugins/kf6/kio/kio_iso.so"
			test -f "$ROOT/usr/share/applications/org.kde.krusader.desktop"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
