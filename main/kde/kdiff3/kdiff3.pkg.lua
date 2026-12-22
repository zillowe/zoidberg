local version = ZOI.VERSION or "1.12.6"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Alpine Linux's sha512sums (Arch
-- Linux pins the same file by sha256). Upstream signs it with Michael
-- Reeves' key (EE56D710885D36FB1E4D21F3F442B36D614B06BC, listed by Arch
-- Linux), whose only user ID is bound with a SHA-1 self-signature that
-- Zoi's verifier rejects, so the pinned hash is the trust anchor.
local sha512 =
	"67e079e0ec0670489374d65b9714fe3b1ac526bbb39deca9bf9b8a83cc81cc1aa50cf04b10cf37aaa84d972acad64ceb9f4ecf4f7a8a5d988fb65dc848e10f41"
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"BSD-2-Clause",
	"CC0-1.0",
	"GPL-2.0-or-later",
	"MIT",
}

-- KDiff3, a two- and three-way file and directory comparison and merge
-- tool, as Arch Linux builds it (KF6, with the handbook and the Dolphin
-- "Compare with KDiff3" file item action). Upstream's unit tests run in
-- test() on Qt's offscreen platform, as Alpine Linux's check() runs them
-- (Arch Linux does not run them). Krusader (@main/kde/krusader) can use it
-- for comparing and synchronising.

metadata({
	name = "kdiff3",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A file comparator/merge tool",
	website = "https://apps.kde.org/kdiff3/",
	git = "https://invent.kde.org/sdk/kdiff3",
	license = "BSD-2-Clause AND CC0-1.0 AND GPL-2.0-or-later AND MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Joachim Eibl and Michael Reeves",
		website = "https://apps.kde.org/kdiff3/",
	},
	bins = { "kdiff3" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "kdiff3" },
		hints = { dnf = "kdiff3", pacman = "kdiff3", apt = "kdiff3" },
	},
	tags = { "kde", "qt6", "diff", "merge", "development", "desktop" },
	sources = {
		{
			url = "https://download.kde.org/stable/kdiff3/kdiff3-" .. version .. ".tar.xz",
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
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/icu",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@main/boost:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kconfigwidgets:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kcrash:dev",
					"zoi:@main/kde/kdoctools:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-tools:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/icu",
			"zoi:@main/kde/kconfig",
			"zoi:@main/kde/kconfigwidgets",
			"zoi:@main/kde/kcoreaddons",
			"zoi:@main/kde/kcrash",
			"zoi:@main/kde/ki18n",
			"zoi:@main/kde/kio",
			"zoi:@main/kde/kwidgetsaddons",
			"zoi:@main/kde/kxmlgui",
			"zoi:@main/kde/qt6-base",
		},
	},
})

local src = "kdiff3-" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			-- As Arch Linux: helpers in /usr/lib, not /usr/libexec.
			"-DCMAKE_INSTALL_LIBEXECDIR=lib",
			"-DBUILD_TESTING=ON",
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
	-- Upstream's tests, on Qt's offscreen platform with a private home and
	-- runtime directory; then the staged files.
	sh.run([[
		rm -rf test-home && mkdir -p test-home/run && chmod 0700 test-home/run
		HOME="$PWD/test-home" XDG_RUNTIME_DIR="$PWD/test-home/run" QT_QPA_PLATFORM=offscreen \
			ctest --test-dir build --output-on-failure
		test -x "$ROOT/usr/bin/kdiff3"
		readelf -d "$ROOT/usr/bin/kdiff3" | grep -q 'libicuuc'
		test -f "$ROOT/usr/lib/qt6/plugins/kf6/kfileitemaction/kdiff3fileitemaction.so"
		test -f "$ROOT/usr/share/applications/org.kde.kdiff3.desktop"
		test -d "$ROOT/usr/share/doc/HTML/en/kdiff3"
	]])
	return true
end
