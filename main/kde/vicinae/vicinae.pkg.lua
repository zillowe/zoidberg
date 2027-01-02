local version = ZOI.VERSION or "0.31.3"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the v0.31.2 tag (upstream publishes no source
-- tarball and signs nothing). The hash is the AUR's vicinae sha256sums
-- (a source build of this tag); nobody publishes a sha512.
local sha256 = "708e1222082bc525cdb249b3c647cb27615fbc4bcd2a0b26d3d05956fd0f241b"
-- The tag's commit, which `vicinae version` reports (the archive has no
-- git history; the AUR asks GitHub's API for it at build time).
local commit = "ed0e22a"

-- JKQtMathText (LaTeX rendering for the calculator and notes), built into
-- Vicinae from the JKQtPlotter commit upstream's cmake/MathText.cmake pins,
-- by that file's URL and sha256. Nothing else packages this snapshot.
local jkqt_commit = "d9b6f18eac22f5e9959a5415d7ba0d8780f24585"
local jkqt_sha256 = "e64716932c2e56e97041bcb4dbabe7c9045ea7d60addc4edb38eed43425286e8"

-- esbuild bundles the TypeScript extension runtime. npm would install it
-- as a prebuilt Go binary (@esbuild/linux-x64); instead this exact version,
-- the one extension-manager's package-lock.json pins (the JavaScript side
-- refuses any other), is built from source with the system Go. Its module
-- and golang.org/x/sys (the one esbuild's go.mod requires) come from the Go
-- module proxy, checked against these go.sum lines: the hashes
-- sum.golang.org publishes for them.
local esbuild_version = "0.25.9"
local go_sum = {
	"github.com/evanw/esbuild v0.25.9 h1:aU7GVC4lxJGC1AyaPwySWjSIaNLAdVEEuq3chD0Khxs=",
	"github.com/evanw/esbuild v0.25.9/go.mod h1:D2vIQZqV/vIf/VRHtViaUtViZmG7o+kKmlBfVQuRi48=",
	"golang.org/x/sys v0.0.0-20220715151400-c0bba94af5f8 h1:0A+M6Uqn+Eje4kHMK80dtF3JCXC4ykBgQG4Fe06QRhQ=",
	"golang.org/x/sys v0.0.0-20220715151400-c0bba94af5f8/go.mod h1:oPkhp1MJrh7nUepCBck5+mAzfO9JrbApNNgaTdGDITg=",
}
local xsys_version = "v0.0.0-20220715151400-c0bba94af5f8"

-- Vicinae, a launcher for Wayland and X11 desktops (C++ and Qt Quick, with
-- Raycast-compatible TypeScript extensions run on the system Node.js),
-- built from source as the AUR's vicinae and Terra (Fyra Labs' Fedora
-- repository) build it, on system libraries: glaze (@main/glaze 9.1.0,
-- not the 7.2.0 upstream fetches: 9.x has the fix for Qt's emit macro),
-- numen (@main/numen), cmark-gfm (@main/cmark-gfm), KSyntaxHighlighting,
-- QtKeychain and layer-shell-qt. Nothing is fetched at configure time
-- (FETCHCONTENT_FULLY_DISCONNECTED): JKQtMathText comes from the source
-- above with upstream's four patches (cmake/patches), applied here as
-- upstream's FetchContent step applies them, since FetchContent skips its
-- patch step for a given source directory.
--
-- The extension API package and the extension manager are built from
-- their npm dependencies exactly as upstream's package-lock.json files pin
-- them (every one with an integrity hash; the only other entries are the
-- in-tree ../api and ../raycast-api-compat links), installed with npm ci
-- in prepare() (upstream's build would run it in the middle of the build:
-- INSTALL_NODE_MODULES=OFF), without install scripts (upstream's .npmrc
-- sets that too) and without optional packages: those are prebuilt native
-- binaries (esbuild's and Biome's, fsevents), and Biome is only upstream's
-- formatter. Extensions run on the system Node.js
-- (VICINAE_NODE_RUNTIME_DOWNLOAD=OFF, upstream's default for distribution
-- builds), not the Node.js binary upstream's own releases download.
--
-- Left off: local dictation (LOCAL_AI, upstream's default; the AUR turns it
-- on with whisper.cpp fetched in the build). The maintainer kept it off for
-- this first source build: its helper (vicinae-inference) embeds a Silero
-- voice-activity model shipped in the source tree as prebuilt weights, and
-- would link @main/whisper-cpp 1.9.6 where upstream pins and tests 1.9.3.
-- Dictation with cloud models works without it. Also left off: upstream's
-- Catch2 tests (BUILD_TESTS, off in the AUR and Terra builds too); test()
-- checks the staged programs instead.
--
-- Still bundled, as upstream builds them in (its CMake has no option to
-- use system copies): SQLCipher (an encrypted SQLite), pugixml, the zip
-- library, CLI11, toml++, rang and Kirigami's WheelHandler (vendor/).
--
-- Installed as the prebuilt build was: the user service (vicinae.service,
-- started by the desktop session), the desktop files (the launcher and the
-- vicinae:// deep link handler), the uinput modules-load.d file, and file
-- capabilities on vicinae-input-server (it reads /dev/input to expand
-- snippets), set by the hooks below as the AUR's install script sets them.

metadata({
	name = "vicinae",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Focused, native and extensible launcher for your desktop",
	title = "Vicinae",
	long_description = [[
Vicinae is a launcher that is used with the keyboard.

- Opens applications and finds files
- Switches between windows
- Keeps a history of the clipboard
- Calculates, and finds emoji
- Expands snippets, which are short words that stand for longer texts

Extensions add more. They come from Vicinae's store or from that of Raycast, a launcher for macOS, many of whose extensions work here too.
]],
	screenshots = {
		{ url = "https://raw.githubusercontent.com/vicinaehq/vicinae/v" .. version .. "/extra/screenshot.png", caption = "Favorites and suggestions" },
		{ url = "https://raw.githubusercontent.com/vicinaehq/vicinae/v" .. version .. "/.github/assets/clipboard-history-gruvbox.png", caption = "The history of the clipboard" },
		{ url = "https://raw.githubusercontent.com/vicinaehq/vicinae/v" .. version .. "/.github/assets/theme-view.png", caption = "Choosing a theme" },
	},
	categories = { "utilities" },
	website = "https://docs.vicinae.com",
	git = "https://github.com/vicinaehq/vicinae",
	-- Vicinae's own code, and the bundled JKQtMathText, Kirigami
	-- WheelHandler, SQLCipher, CLI11, pugixml, toml++ and zip libraries
	-- and its fonts (Outfit, Geist Mono, Noto and JKQtMathText's XITS).
	-- Vicinae's own code is GPL-3.0-only: the tag's LICENSE is the bare
	-- GPLv3 text and neither the README nor any source header grants "or
	-- any later version" (only Nix's expressions say gpl3Plus). Its
	-- TypeScript API and extension manager, which it ships, are ISC.
	license = "GPL-3.0-only AND ISC AND LGPL-2.1-or-later AND LGPL-2.0-or-later AND BSD-3-Clause AND MIT AND Unlicense AND OFL-1.1",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Vicinae contributors",
		website = "https://github.com/vicinaehq/vicinae",
	},
	bins = { "vicinae" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- A large C++ and Qt Quick build: CI's bigger runner, with more time.
	ci = {
		tags = { ["linux-amd64"] = "saas-linux-2xlarge-amd64", linux = "saas-linux-2xlarge-amd64" },
		timeout = "5h",
	},
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "vicinae" },
		hints = { pacman = "vicinae" },
	},
	tags = { "launcher", "wayland", "qt", "productivity", "gui" },
	sources = {
		{
			url = "https://github.com/vicinaehq/vicinae/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "vicinae-" .. version .. ".tar.gz",
			sha256 = sha256,
		},
		{
			url = "https://github.com/jkriege2/JKQtPlotter/archive/" .. jkqt_commit .. ".tar.gz",
			name = "JKQtPlotter-" .. jkqt_commit .. ".tar.gz",
			sha256 = jkqt_sha256,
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
					-- applies upstream's JKQtMathText patches, as upstream does
					"zoi:@core/git",
					-- builds esbuild
					"zoi:@core/go",
					"zoi:@core/libxkbcommon",
					"zoi:@core/ninja",
					"zoi:@core/nodejs",
					"zoi:@core/nodejs:npm",
					"zoi:@core/openssl",
					"zoi:@core/pkgconf",
					"zoi:@core/systemd:libs",
					"zoi:@core/wayland",
					"zoi:@core/wayland-protocols",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxcb:dev",
					"zoi:@core/xorg/xcb-util-keysyms:dev",
					"zoi:@main/cmark-gfm:dev",
					"zoi:@main/glaze",
					"zoi:@main/kde/layer-shell-qt:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/declarative:dev",
					"zoi:@main/kde/qt6/multimedia:dev",
					"zoi:@main/kde/qt6/shadertools:dev",
					"zoi:@main/kde/qt6/svg:dev",
					"zoi:@main/kde/qt6/tools:dev",
					-- Qt's own catalogs, merged into Vicinae's translations
					"zoi:@main/kde/qt6/translations",
					"zoi:@main/kde/qt6/wayland:dev",
					"zoi:@main/kde/qtkeychain-qt6:dev",
					"zoi:@main/kde/syntax-highlighting:dev",
					"zoi:@main/libqalculate:dev",
					"zoi:@main/numen:dev",
				},
			},
		},
	},
	-- As the AUR's vicinae: the libraries the programs link, Node.js for
	-- TypeScript extensions, and setcap for the hooks.
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/libcap",
			"zoi:@core/libxkbcommon",
			"zoi:@core/nodejs",
			"zoi:@core/openssl",
			"zoi:@core/systemd:libs",
			"zoi:@core/wayland",
			"zoi:@core/xorg/libxcb",
			"zoi:@core/xorg/xcb-util-keysyms",
			"zoi:@main/cmark-gfm",
			"zoi:@main/kde/layer-shell-qt",
			"zoi:@main/kde/qt6/base",
			"zoi:@main/kde/qt6/declarative",
			"zoi:@main/kde/qt6/multimedia",
			"zoi:@main/kde/qt6/svg",
			"zoi:@main/kde/qt6/wayland",
			"zoi:@main/kde/qtkeychain-qt6",
			"zoi:@main/kde/syntax-highlighting",
			"zoi:@main/libqalculate",
			"zoi:@main/numen",
		},
		optional = {
			"zoi:@core/kmod: load the uinput module at once (otherwise at the next boot)",
		},
	},
	test = {
		required = {
			"zoi:@core/binutils",
			"zoi:@core/grep",
			"zoi:@main/desktop-file-utils",
		},
	},
})

local src = "vicinae-" .. version
local jkqt = "JKQtPlotter-" .. jkqt_commit

-- Every shell step gets these. Go builds with the toolchain it has, into
-- module and build caches in the build directory; npm uses its cache there
-- and never asks the registry for update notices.
local env = {
	SRC = src,
	JKQT = jkqt,
	VER = version,
	COMMIT = commit,
	ESBUILD_VER = esbuild_version,
	XSYS_VER = xsys_version,
	GO_SUM = table.concat(go_sum, "\n"),
	GOTOOLCHAIN = "local",
	GOFLAGS = "-trimpath -mod=readonly -modcacherw",
	CGO_ENABLED = "0",
	npm_config_update_notifier = "false",
	npm_config_audit = "false",
	npm_config_fund = "false",
}

-- The esbuild program built() makes, for esbuild's JavaScript API.
local esbuild_bin = "esbuild-go/esbuild"

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			export GOPATH="$PWD/gopath" GOMODCACHE="$PWD/gopath/pkg/mod" GOCACHE="$PWD/gocache"
			export npm_config_cache="$PWD/npm-cache"
			root="$PWD"

			# JKQtMathText: upstream's patches, in upstream's order, with
			# upstream's command (git apply, kept out of any enclosing
			# repository).
			cd "$root/$JKQT"
			for p in implication font-discovery latex-braces no-widgets; do
				GIT_CEILING_DIRECTORIES="$root" git apply --ignore-whitespace \
					"$root/$SRC/cmake/patches/jkqtmathtext-$p.patch"
			done

			# Configure-time writes into the install prefix on the build
			# host (creating /usr directories and deleting
			# /usr/share/vicinae/themes): install() creates what it needs.
			cd "$root/$SRC"
			test "$(grep -cE '^\s*(make_directory\(|file\(REMOVE_RECURSE \$\{VICINAE_THEME_DIR\}\))' CMakeLists.txt)" = 5
			sed -i -E '/^\s*(make_directory\(|file\(REMOVE_RECURSE \$\{VICINAE_THEME_DIR\}\))/d' CMakeLists.txt

			# The npm dependencies of the API package and the extension
			# manager, as their lockfiles pin them.
			cd "$root/$SRC/src/typescript"
			test "$(node -p "require('./extension-manager/package-lock.json').packages['node_modules/esbuild'].version")" = "$ESBUILD_VER"
			for d in api extension-manager; do
				(cd "$d" && npm ci --ignore-scripts --omit=optional)
			done

			# esbuild's Go modules, checked against the pinned go.sum.
			mkdir -p "$root/esbuild-go"
			cd "$root/esbuild-go"
			printf 'module zoidberg.invalid/vicinae-esbuild\n\ngo 1.21\n\nrequire github.com/evanw/esbuild v%s\n\nrequire golang.org/x/sys %s // indirect\n' \
				"$ESBUILD_VER" "$XSYS_VER" > go.mod
			printf '%s\n' "$GO_SUM" > go.sum
			go mod download
			go mod verify
		]],
			env
		)
	end)
end

function build()
	once.run("built", function()
		sh.run(
			[[
			export GOPATH="$PWD/gopath" GOMODCACHE="$PWD/gopath/pkg/mod" GOCACHE="$PWD/gocache"
			export GOPROXY=off
			cd esbuild-go
			go build -o esbuild github.com/evanw/esbuild/cmd/esbuild
			test "$(./esbuild --version)" = "$ESBUILD_VER"
		]],
			env
		)
		cmake.configure(src, "build", {
			"-DVICINAE_GIT_TAG=v" .. version,
			"-DVICINAE_GIT_COMMIT_HASH=" .. commit,
			"-DVICINAE_PROVENANCE=zoidberg",
			"-DUSE_SYSTEM_GLAZE=ON",
			"-DUSE_SYSTEM_NUMEN=ON",
			"-DUSE_SYSTEM_CMARK_GFM=ON",
			"-DUSE_SYSTEM_KF6=ON",
			"-DUSE_SYSTEM_QT_KEYCHAIN=ON",
			"-DUSE_SYSTEM_LAYER_SHELL=ON",
			"-DLOCAL_AI=OFF",
			"-DTYPESCRIPT_EXTENSIONS=ON",
			"-DINSTALL_NODE_MODULES=OFF",
			"-DVICINAE_NODE_RUNTIME_DOWNLOAD=OFF",
			"-DBUILD_TESTS=OFF",
			"-DFETCHCONTENT_FULLY_DISCONNECTED=ON",
			"-DFETCHCONTENT_SOURCE_DIR_JKQTMATHTEXT=" .. BUILD_DIR .. "/" .. jkqt,
		})
		-- The extension runtime's bundling (npm run build) runs offline,
		-- on the esbuild built above.
		sh.run(
			[[
			export ESBUILD_BINARY_PATH="$PWD/$ESBUILD"
			export npm_config_offline=true npm_config_cache="$PWD/npm-cache"
			cmake --build build -j"$(nproc)"
		]],
			{
				ESBUILD = esbuild_bin,
				npm_config_update_notifier = "false",
			}
		)
	end)
end

function package()
	cmake.install("build")
	zlicense(src .. "/LICENSE")
	zlicense(src .. "/src/server/LICENSE", "LICENSE.server")
	zlicense(src .. "/vendor/kirigami-wheelhandler/COPYING", "COPYING.kirigami-wheelhandler")
	zlicense(jkqt .. "/LICENSE", "LICENSE.JKQtPlotter")
end

-- As the AUR's vicinae install script: the snippet server reads
-- /dev/input, and paste goes through /dev/uinput, whose module is loaded
-- from modules-load.d only from the next boot on.
local set_caps = [[
	if ! setcap cap_dac_override+ep /usr/libexec/vicinae/vicinae-input-server; then
		echo "vicinae: could not set file capabilities on vicinae-input-server" >&2
	fi
	if command -v modprobe > /dev/null; then
		modprobe uinput || echo "vicinae: could not load uinput; snippets and paste may work only after a reboot" >&2
	fi
]]

hooks({
	post_install = { set_caps },
	post_upgrade = { set_caps },
})

function test()
	-- The staged programs and data: the CLI reports this release, the
	-- server links the system libraries (nothing bundled in their place),
	-- and the extension runtime was bundled.
	sh.run(
		[[
		lx="$ROOT/usr/libexec/vicinae"
		"$ROOT/usr/bin/vicinae" version | grep -qF "Version v$VER (commit $COMMIT)"
		for p in vicinae-server vicinae-input-server vicinae-file-indexer \
			vicinae-data-control-server vicinae-browser-link vicinae-mcp; do
			test -x "$lx/$p"
		done
		test ! -e "$lx/vicinae-inference"
		needed="$(readelf -d "$lx/vicinae-server")"
		for l in libnumen libcmark-gfm libcmark-gfm-extensions libqalculate \
			libqt6keychain libKF6SyntaxHighlighting; do
			printf '%s\n' "$needed" | grep -q "NEEDED.*\[$l\.so"
		done
		# layer-shell-qt is used through its QML module only.
		test -f /usr/lib/qt6/qml/org/kde/layershell/qmldir
		test -s build/extension-runtime.js
		test -f "$ROOT/usr/share/vicinae/themes/ayu-dark.toml"
		desktop-file-validate "$ROOT/usr/share/applications/vicinae.desktop"
		desktop-file-validate "$ROOT/usr/share/applications/vicinae-url-handler.desktop"
		test -f "$ROOT/usr/share/icons/hicolor/512x512/apps/vicinae.png"
		grep -qx uinput "$ROOT/usr/lib/modules-load.d/vicinae.conf"
		grep -q '^ExecStart=vicinae server' "$ROOT/usr/lib/systemd/user/vicinae.service"
		test ! -e "$ROOT/usr/include"
	]],
		{ VER = version, COMMIT = commit }
	)
	return true
end
