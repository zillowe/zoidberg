local version = ZOI.VERSION or "0.12.0"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"78f5ead829d5025c7cb9e01b33819514d795651d1d932c03bd8cc2ad5d427e5aaaeeb6016820d5a7bb9907f6df1142a0fbc097830d7c63b01f77d2167a0c9264"
-- The keys Arch Linux lists (the copies @main/kde/qca-qt6 and
-- @main/kde/bluedevil use).
local signing_keys = {
	"CB9387521E1EE0127DA804843FDBB55084CC5D84", -- Harald Sitter
	"E0A3EB202F8E57528E13E72FD7574483BB57B18D", -- Jonathan Esk-Riddell
}
-- The license texts upstream ships (it has no LICENSES/ directory).
local licenses = {
	"COPYING.LIB",
}

-- The VLC backend for Phonon (Qt 6), playing through libVLC from @main/vlc, as
-- Arch Linux builds it (Fedora's default Phonon backend). Upstream's tests are
-- not built: Arch Linux builds without them; test() checks the staged files.

metadata({
	name = "phonon-qt6-vlc",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Phonon VLC backend",
	website = "https://community.kde.org/Phonon",
	git = "https://invent.kde.org/libraries/phonon-vlc",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The KDE Community",
		website = "https://kde.org/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		files = { "/usr/lib/qt6/plugins/phonon4qt6_backend/phonon_vlc_qt6.so" },
		hints = { dnf = "phonon-qt6-backend-vlc", pacman = "phonon-qt6-vlc" },
	},
	tags = { "kde", "qt6", "multimedia", "phonon", "vlc" },
	sources = {
		{
			url = "https://download.kde.org/stable/phonon/phonon-backend-vlc/"
				.. version
				.. "/phonon-backend-vlc-"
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
					"zoi:@core/gettext",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/phonon:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-tools:dev",
					"zoi:@main/vlc:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@main/kde/phonon",
			"zoi:@main/kde/qt6-base",
			"zoi:@main/vlc:libvlc",
			"zoi:@main/vlc:plugins-base",
		},
	},
})

local src = "phonon-backend-vlc-" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBUILD_TESTING=OFF",
			-- Qt 6 only, as Arch Linux.
			"-DPHONON_BUILD_QT5=OFF",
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
			test -f "$ROOT/usr/lib/qt6/plugins/phonon4qt6_backend/phonon_vlc_qt6.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
