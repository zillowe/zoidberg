local version = ZOI.VERSION or "3.3.6"
local sh = REQUIRE("sh")
-- Upstream publishes no source tarball or signature. This is GitHub's
-- archive of the v3.3.6 tag; its sha256 is the one the AUR's equibop
-- (the source build) lists. Nobody publishes a sha512.
local sha256 = "97dd06c88b7821645ffeab79d464d7fe3b6941f407de91dcfafa3b9a0198fc29"
-- The AppStream metadata upstream attaches to the release (the tag has
-- none); its sha512 was taken from the release asset, which upstream's
-- maintainer replaced on 2026-12-19 (GitHub's sha256: f4afea47...).
local metainfo_sha512 = "4d5171483de2c19d7be5464e17266d75290077e7ffe0515fe61f5a29c1f06d6eedc7c0ec6021e51cd1e4d89d658e655595ee9e605b67fe41d6ac0c17b8e76af0"

-- A source build in the extra tier with prebuilt components (Zoidberg
-- guidelines, 3.4), as the AUR's equibop builds it: Equibop's TypeScript
-- is bundled with esbuild and packed with electron-builder, from the npm
-- packages upstream's bun.lock pins (each checked against its integrity
-- hash by `bun install --frozen-lockfile`). It stays in extra because
-- Electron is upstream's binary: Zoidberg does not build Chromium.
--
-- Electron is the release the lockfile pins (electron@45.6.1), pinned by
-- the sha256 Electron's SHASUMS256.txt lists for that release, and given
-- to electron-builder as electronDist, so nothing downloads it. Its Node
-- headers (pinned by the SHASUMS256.txt of Electron's headers server)
-- build the native modules:
--
-- * Built here with node-gyp against Electron's headers: libvesktop
--   (packages/libvesktop, the tray and D-Bus helper; upstream's prebuilt
--   copies in the tag are deleted) and uiohook-napi 1.5.5 (global
--   keybinds, from the C sources in its npm package).
-- * Prebuilt, from the npm packages the lockfile pins:
--   - @vencord/venmic 7.2.5 (screen share audio through PipeWire): its
--     CMake build fetches its C++ dependencies with CPM at build time;
--   - @vencord/game-detection 0.1.0-alpha.1 (Rust, rich presence game
--     detection): the npm package carries no source;
--   - Electron itself, and its FFmpeg, ANGLE, SwiftShader and Vulkan
--     loader copies.
-- * Used only while building, not shipped: esbuild's binary, the
--   oxlint/oxfmt binaries the lockfile installs, Bun (@extra/bun) and
--   electron-builder's app-builder-bin.
local electron_version = "45.6.1"
local electron_sha256 = {
	x64 = "c0970f342bf3d1483195437015f1bb0d319478f6c3d210d538ed21e4222f6a3c",
	arm64 = "1943c907c218ad10579a0cab7b2a0e19c4ad3c3c0206f571de58b1cdba536213",
}
local headers_sha256 = "d8770b151d5c252ba2808c19cca3caefc38e862df02bfba6b0b187e932127989"
-- electron-builder's (and Node's) architecture names.
local earch = ({ amd64 = "x64", arm64 = "arm64" })[SYSTEM.ARCH] or "x64"
local other_arch = earch == "x64" and "arm64" or "x64"
local unpacked = earch == "x64" and "linux-unpacked" or "linux-arm64-unpacked"
local electron_zip = "electron-v" .. electron_version .. "-linux-" .. earch .. ".zip"
--
-- Installed as the AUR's equibop installs it: the app in /usr/lib/equibop
-- and a /usr/bin/equibop launcher (files/equibop.sh) that adds the flags
-- in equibop-flags.conf and runs Equibop as a Wayland client on Wayland.
-- The desktop file is named after Electron's Wayland app ID (equibop), so
-- the AppStream metadata's launchable is renamed to match. chrome-sandbox
-- is setuid root as electron-builder's own packages make it on systems
-- without unprivileged user namespaces; with them, Chromium sandboxes
-- itself without it.

metadata({
	name = "equibop",
	repo = "extra",
	version = version,
	revision = "2",
	-- Electron's binaries stay as upstream ships them (the AUR's equibop:
	-- !strip).
	debug = { strip = false },
	description = "Custom Discord desktop client with Equicord built in",
	long_description = [[
Equibop is a desktop application for Discord with Equicord, a collection of plugins and themes for Discord, built in.

On Linux it can share the screen together with its sound.

It is made by the Equicord project, not by Discord.
]],
	categories = { "internet" },
	website = "https://equicord.org",
	git = "https://github.com/Equicord/Equibop",
	-- Equibop is GPL-3.0-or-later; the Electron runtime it ships is MIT,
	-- with Chromium's licences (LICENSES.chromium.html in the bundle).
	license = "GPL-3.0-or-later AND MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Equicord contributors",
		website = "https://equicord.org",
	},
	bins = { "equibop" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	ci = {
		-- Installs the npm dependency set, builds two native modules and
		-- packs Electron.
		tags = {
			["linux-amd64"] = "saas-linux-large-amd64",
			linux = "saas-linux-large-amd64",
		},
	},
	types = { "source" },
	quiet = { "build" },
	-- Electron's own copies of FFmpeg, ANGLE, SwiftShader and the Vulkan
	-- loader and the app's native modules in /usr/lib/equibop: other
	-- packages must not resolve those libraries to it.
	provides_exclude = { "^so:.*$" },
	-- Not ZoiOS-only: an Electron app, which runs on other systems too.
	-- There, the host provides its ZoiOS-only dependencies (their compat
	-- tables).
	tags = { "discord", "chat", "electron", "gui" },
	sources = {
		{
			url = "https://github.com/Equicord/Equibop/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "equibop-" .. version .. ".tar.gz",
			sha256 = sha256,
		},
		{
			url = "https://github.com/Equicord/Equibop/releases/download/v"
				.. version
				.. "/org.equicord.equibop.metainfo.xml",
			sha512 = metainfo_sha512,
		},
		-- Unpacked by prepare() with unzip, which keeps the binaries' modes.
		{
			url = "https://github.com/electron/electron/releases/download/v"
				.. electron_version
				.. "/"
				.. electron_zip,
			sha256 = electron_sha256[earch],
			extract = false,
		},
		{
			url = "https://artifacts.electronjs.org/headers/dist/v"
				.. electron_version
				.. "/node-v"
				.. electron_version
				.. "-headers.tar.gz",
			sha256 = headers_sha256,
			extract = "electron-headers",
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/coreutils",
					"zoi:@core/findutils",
					"zoi:@core/gcc",
					"zoi:@core/glib2:devel",
					"zoi:@core/make",
					"zoi:@core/nodejs",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/sed",
					"zoi:@core/unzip",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxrandr:dev",
					"zoi:@core/xorg/libxt:dev",
					"zoi:@core/xorg/libxtst:dev",
					"zoi:@extra/bun",
				},
			},
		},
	},
	-- The libraries Electron links and loads (as Arch Linux's electron),
	-- GLib for libvesktop and the X libraries uiohook-napi links.
	runtime = {
		required = {
			"zoi:@core/alsa/lib",
			"zoi:@core/dbus",
			"zoi:@core/expat",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/hicolor-icon-theme",
			"zoi:@core/libdrm",
			"zoi:@core/libxkbcommon",
			"zoi:@core/nspr",
			"zoi:@core/nss",
			"zoi:@core/pulseaudio:libs",
			"zoi:@core/systemd:libs",
			"zoi:@core/xorg/libx11",
			"zoi:@core/xorg/libxcb",
			"zoi:@core/xorg/libxcomposite",
			"zoi:@core/xorg/libxdamage",
			"zoi:@core/xorg/libxext",
			"zoi:@core/xorg/libxfixes",
			"zoi:@core/xorg/libxrandr",
			"zoi:@core/xorg/libxt",
			"zoi:@core/xorg/libxtst",
			"zoi:@main/at-spi2-core",
			"zoi:@main/cairo",
			"zoi:@main/cups:libs",
			"zoi:@main/gnome/gtk3",
			"zoi:@main/mesa",
			"zoi:@main/pango",
			"zoi:@main/xdg-utils",
		},
		optional = {
			"zoi:@core/libsecret: keep the login token in the Secret Service (GNOME Keyring, KeePassXC)",
			"zoi:@main/kde/kwallet: keep the login token in KWallet on Plasma",
			"zoi:@main/libnotify: notifications",
			"zoi:@main/pipewire: screen sharing on Wayland",
			"zoi:@main/xdg-desktop-portal: screen sharing and file dialogs on Wayland",
		},
	},
	test = {
		required = {
			"zoi:@core/grep",
			"zoi:@core/nodejs",
		},
	},
})

local src = "Equibop-" .. version
-- Every shell step gets these. Bun's package cache stays in the build
-- directory; CI=true keeps Bun and electron-builder non-interactive.
local env = {
	VER = version,
	SRC = src,
	EVER = electron_version,
	EARCH = earch,
	OTHER_ARCH = other_arch,
	UNPACKED = unpacked,
	ZIP = electron_zip,
	CI = "true",
}

function prepare()
	-- Electron, unpacked for electron-builder; the npm dependencies,
	-- exactly as bun.lock pins them, without running their install scripts
	-- (Electron's would download it); and no prebuilt libvesktop.
	sh.run(
		[[
		rm -rf electron-dist
		unzip -q "$ZIP" -d electron-dist
		test -x electron-dist/electron
		test "$(cat electron-dist/version)" = "$EVER"
		test -f electron-headers/*/include/node/node_api.h
		export BUN_INSTALL_CACHE_DIR="$PWD/bun-cache"
		cd "$SRC"
		bun install --frozen-lockfile --ignore-scripts
		rm -rf packages/libvesktop/prebuilds
		test -f node_modules/node-gyp/bin/node-gyp.js
		test "$(node -p 'require("./node_modules/electron/package.json").version')" = "$EVER"
	]],
		env
	)
end

function build()
	-- The two native modules against Electron's headers, put where
	-- upstream's build script copies them from; the bundles (the script
	-- copies the modules into static/dist, and only warns when one is
	-- missing, so the copies are checked); the other architecture's
	-- prebuilt modules dropped; then the app packed with the pinned
	-- Electron.
	sh.run(
		[[
		w="$PWD"
		headers="$(dirname "$(dirname "$(dirname "$(echo "$w"/electron-headers/*/include/node/node_api.h)")")")"
		export BUN_INSTALL_CACHE_DIR="$w/bun-cache"
		export npm_config_nodedir="$headers"
		cd "$SRC"
		gyp() { node "$w/$SRC/node_modules/node-gyp/bin/node-gyp.js" rebuild --nodedir="$headers" --arch="$EARCH"; }
		(cd packages/libvesktop && gyp)
		test -s packages/libvesktop/build/Release/vesktop.node
		(cd node_modules/uiohook-napi && gyp)
		install -Dm755 node_modules/uiohook-napi/build/Release/uiohook_napi.node \
			"node_modules/uiohook-napi/prebuilds/linux-$EARCH/uiohook-napi.node"
		bun run build
		cmp packages/libvesktop/build/Release/vesktop.node "static/dist/libvesktop-$EARCH.node"
		cmp node_modules/uiohook-napi/build/Release/uiohook_napi.node "static/dist/uiohook-napi-$EARCH.node"
		test -s "static/dist/venmic-$EARCH.node"
		test -s "static/dist/game-detection-$EARCH.node"
		rm -f static/dist/*-"$OTHER_ARCH".node
		node node_modules/electron-builder/cli.js --linux --dir "--$EARCH" --publish never \
			-c.electronDist="$w/electron-dist" -c.electronVersion="$EVER"
		test -x "dist/$UNPACKED/equibop"
	]],
		env
	)
end

function package()
	sh.run(
		[[
		L="$ROOT/usr/lib/equibop"
		install -dm755 "$L"
		cp -a --no-preserve=ownership "$SRC/dist/$UNPACKED"/. "$L"/
		chmod 4755 "$L/chrome-sandbox"
		install -Dm755 "$PKGLUADIR/files/equibop.sh" "$ROOT/usr/bin/equibop"
		install -Dm644 "$PKGLUADIR/files/equibop.desktop" "$ROOT/usr/share/applications/equibop.desktop"
		install -Dm644 "$SRC/static/icon.png" "$ROOT/usr/share/icons/hicolor/256x256/apps/org.equicord.equibop.png"
		install -Dm644 "$SRC/build/icon.svg" "$ROOT/usr/share/icons/hicolor/scalable/apps/org.equicord.equibop.svg"
		sed 's|<launchable type="desktop-id">org.equicord.equibop.desktop</launchable>|<launchable type="desktop-id">equibop.desktop</launchable>|' \
			org.equicord.equibop.metainfo.xml > metainfo.xml
		grep -q '<launchable type="desktop-id">equibop.desktop</launchable>' metainfo.xml
		install -Dm644 metainfo.xml "$ROOT/usr/share/metainfo/org.equicord.equibop.metainfo.xml"
	]],
		env
	)
	zlicense(src .. "/LICENSE")
	zlicense(src .. "/dist/" .. unpacked .. "/LICENSE.electron.txt")
	zlicense(src .. "/dist/" .. unpacked .. "/LICENSES.chromium.html")
end

function test()
	-- The packed app runs on the pinned Electron, carries the native
	-- modules built here (and none for the other architecture), and the
	-- launcher, icons and metadata are in place.
	sh.run(
		[[
		L="$ROOT/usr/lib/equibop"
		test -x "$L/equibop"
		test -u "$L/chrome-sandbox"
		test -f "$L/resources/app.asar"
		test "$(cat "$L/version")" = "$EVER"
		# A file from app.asar (or its .unpacked sibling), read with the
		# asar module the lockfile installed.
		asar_file() {
			node -e 'const a = require(process.argv[1]); process.stdout.write(a.extractFile(process.argv[2], process.argv[3]))' \
				"$PWD/$SRC/node_modules/@electron/asar" "$L/resources/app.asar" "$1"
		}
		asar_file "static/dist/libvesktop-$EARCH.node" > t-libvesktop.node
		cmp "$SRC/packages/libvesktop/build/Release/vesktop.node" t-libvesktop.node
		asar_file "static/dist/uiohook-napi-$EARCH.node" > t-uiohook.node
		cmp "$SRC/node_modules/uiohook-napi/build/Release/uiohook_napi.node" t-uiohook.node
		rm -f t-libvesktop.node t-uiohook.node
		test -z "$(find "$L/resources" -name "*-$OTHER_ARCH.node")"
		test -x "$ROOT/usr/bin/equibop"
		test -s "$ROOT/usr/share/icons/hicolor/scalable/apps/org.equicord.equibop.svg"
		grep -q "<release version=\"$VER\"" "$ROOT/usr/share/metainfo/org.equicord.equibop.metainfo.xml"
	]],
		env
	)
	return true
end
