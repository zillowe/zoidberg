local version = ZOI.VERSION or "6.33.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"64af1ff0848cfc38eeea6402444329f4836c9ed2dd02f2102845803a9581bb3d6872c178da8fffa27f418e49e5744f0a45877b42192ad49af763f2964d13a2c2"
-- KDE Frameworks' release managers (listed by Arch Linux), the keys
-- @main/kde/extra-cmake-modules uses.
local signing_keys = {
	"53E6B47B45CEA3E0D5B7457758D0EE648A48B3BB", -- David Faure
	"90A968ACA84537CC27B99EAF2C8DF587A6D4AAC1", -- Nicolas Fella
}

-- As Arch Linux builds it, split as Arch Linux splits it (oxygen-icons and
-- oxygen-icons-svg). Upstream's tests run in test() (they check the theme's
-- icons; Arch Linux does not run them).
--   main: the icons, in sizes from 8x8 to 256x256 (PNG)
--   svg:  the scalable sources of the icons (SVGZ)

metadata({
	name = "oxygen-icons",
	repo = "main/kde",
	version = version,
	revision = "1",
	description = "The Oxygen Icon Theme",
	website = "https://develop.kde.org/products/frameworks/",
	git = "https://invent.kde.org/frameworks/oxygen-icons",
	license = "LGPL-3.0-or-later AND CC0-1.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The KDE Community",
		website = "https://kde.org/",
	},
	sub_packages = { "main", "svg" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		svg = {},
	},
	sub_provides = {
		main = {},
		svg = {},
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
			files = { "/usr/share/icons/oxygen/index.theme" },
			hints = { dnf = "oxygen-icon-theme", pacman = "oxygen-icons" },
		},
	},
	tags = { "kde", "frameworks", "qt6", "icons", "theme", "oxygen" },
	sources = {
		{
			url = "https://download.kde.org/stable/frameworks/"
				.. version:match("^%d+%.%d+")
				.. "/oxygen-icons-"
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
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/qt6-base:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {},
			svg = {
				required = {
					"zoi:@main/kde/oxygen-icons",
				},
			},
		},
	},
})

local src = "oxygen-icons-" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBUILD_TESTING=ON",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "svg" then
		-- Arch Linux's oxygen-icons-svg, from the source tree.
		sh.run(
			[[
			rm -rf "$ROOT"/usr
			cd "$SRC" && find scalable -type f ! -name '*.sh' -exec install -Dm644 {} "$ROOT/usr/share/icons/oxygen/{}" \;
		]],
			{ SRC = src }
		)
	end

	zlicense(src .. "/LICENSES/CC0-1.0.txt")
	zlicense(src .. "/LICENSES/LGPL-3.0-or-later.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			# Upstream's tests, offscreen.
			export QT_QPA_PLATFORM=offscreen HOME="$PWD/test-home" XDG_RUNTIME_DIR="$PWD/test-run"
			mkdir -p "$HOME" && mkdir -p -m 700 "$XDG_RUNTIME_DIR"
			# Without dupe, which needs fdupes (not packaged).
			ctest --test-dir build --output-on-failure -j"$(nproc)" -E '^dupe$'
			# The staged files.
			test -f "$ROOT/usr/share/icons/oxygen/index.theme"
			test -f "$ROOT/usr/share/icons/oxygen/base/16x16/actions/document-open.png"
			test -f "$ROOT/usr/share/icons/oxygen/base/256x256/actions/arrow-down.png"
			test ! -e "$ROOT/usr/share/icons/oxygen/scalable"
		]],
		svg = [[
			test -d "$ROOT/usr/share/icons/oxygen/scalable/actions"
			test -f "$ROOT/usr/share/icons/oxygen/scalable/actions/application-exit.svgz"
			test ! -e "$ROOT/usr/share/icons/oxygen/scalable/export_pngs.sh"
			test ! -e "$ROOT/usr/share/icons/oxygen/index.theme"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
