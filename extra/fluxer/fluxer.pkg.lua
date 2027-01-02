local version = ZOI.VERSION or "2026.1230.214704"
local sh = REQUIRE("sh")
-- Version: the stable desktop release upstream's own Linux packages ship
-- (shell.latest_version in pkgs.fluxer.com/desktop/stable/linux/x64/
-- modules.json, as fluxer_desktop/PACKAGING.md asks distributions to
-- package), built from its tag fluxer-desktop-stable@<version>. Upstream
-- also tags web-app-only and held-back releases; those are not packaged.
--
-- Upstream publishes no source tarball or signature, and nobody publishes
-- a hash of GitHub's archive of the tag (Flathub's app.fluxer.Fluxer pins
-- the tag's commit, Terra builds online, the AUR has only -bin and -git
-- packages).
-- The hash is of our own download: the commit in the tar's header is the
-- tag's (a100389991409fdb991864f562d04ef0640094dc), and the archive's files
-- equal a clone of that commit.
local sha512 = "f17bf4f9793c820decd447cbcdba510b20d7c997c8c65d0df42c1eb163a7a818ddb24cacec5194149bedc283f15a7f4763db687d626af569ea7aaed9a16304e7"

-- A source build in the extra tier with prebuilt components (Zoidberg
-- guidelines, 3.4), following upstream's guide for distributions
-- (fluxer_desktop/PACKAGING.md) and Flathub's app.fluxer.Fluxer: the
-- desktop shell, the web app it bundles (its three Rust crates compiled to
-- WebAssembly) and the 11 Linux native modules (Rust, napi-rs) are built
-- here, offline, from the npm packages upstream's pnpm-lock.yaml pins
-- (each checked against its integrity hash by `pnpm install
-- --frozen-lockfile`) and the crates its Cargo.lock pins (`cargo fetch
-- --locked`, crates.io checksums). It stays in extra because Electron is
-- upstream's binary: Zoidberg does not build Chromium. Upstream's stable
-- channel leaves out its new voice module (fluxer_voice/desktop, with an
-- FFmpeg of its own), so it is not built here either.
--
-- Rust's standard library for wasm32-unknown-unknown, linked into the
-- three .wasm files, is built here from @core/rust:src: @core/rust has only
-- the host's, and rustc refuses rust-lang's own build of it, as that comes
-- from a compiler with another version string.
--
-- These come prebuilt:
--
-- * Electron 44.13.3, the release fluxer_desktop/package.json pins, pinned
--   by the sha256 Electron's SHASUMS256.txt lists for it and given to
--   electron-builder as electronDist (FLUXER_ALLOW_STOCK_ELECTRON=1: stock
--   Electron, without the VA-API fix upstream's own packages carry), with
--   its FFmpeg, ANGLE, SwiftShader and Vulkan loader copies.
-- * Shipped, from the npm packages the lockfile pins: velopack 1.2.0's
--   Linux module (Rust; the updater, which FLUXER_OFFLINE turns off) and
--   hunspell-asm 4.0.2 (hunspell compiled to WebAssembly, the spellcheck
--   fallback).
-- * Shipped, in the source tree as data: DeepFilterNet 3 (df_bg.wasm and
--   its ONNX weights, noise suppression) and MediaPipe's selfie
--   segmentation model (camera effects), as PACKAGING.md lists.
-- * Used only while building, not shipped: pnpm 11.27.0 (upstream's
--   packageManager; its npm package, pinned by the registry's sha512,
--   equal to Flathub's), and the native build tools from npm (rspack and
--   its SWC plugins, esbuild, Tailwind's oxide, Lightning CSS).
local pnpm_version = "11.27.0"
local pnpm_sha512 = "ad12821463bb143295f1fa3ecde77a6b9b97a7990386da800ff57bffc3964dc64b7b1c7559d5dbe5c337aea659ed9c8937d4370bd198ca2009bc6fa0249808e7"
local electron_version = "44.13.3"
local electron_sha256 = {
	x64 = "a0d99f3d753967b721265ecdd6d53ce57877604add9e63e345559a22e5d28bf2",
	arm64 = "a9c55e445ee628367439ce7e958d8ad391207d4fa81f7ba631c0eedded9e147e",
}
-- Upstream's (electron-builder's) architecture names.
local farch = ({ amd64 = "x64", arm64 = "arm64" })[SYSTEM.ARCH] or "x64"
local unpacked = farch == "x64" and "linux-unpacked" or "linux-arm64-unpacked"
local electron_zip = "electron-v" .. electron_version .. "-linux-" .. farch .. ".zip"
--
-- Installed as the AUR's fluxer-bin installs upstream's build: the app in
-- /usr/lib/fluxer, a /usr/bin/fluxer launcher (files/fluxer.sh) that adds
-- the flags in fluxer-flags.conf and runs Fluxer as a Wayland client on
-- Wayland, the desktop entry under the ID the app looks for
-- (app.fluxer.FluxerDesktop, which Wayland windows and fluxer:// links
-- use) and upstream's hicolor icons. As PACKAGING.md asks of distribution
-- builds: FLUXER_OFFLINE=1 (no updater, no .desktop file of its own; its
-- data goes to ~/.config/fluxer-distro), FLUXER_LAUNCH_COMMAND=fluxer
-- (the autostart entry) and FLUXER_SYSTEM_LIBS=1 (the security key module
-- uses the system libfido2 instead of copies next to it). chrome-sandbox
-- is setuid root as electron-builder's own packages make it on systems
-- without unprivileged user namespaces; with them, Chromium sandboxes
-- itself without it.

metadata({
	name = "fluxer",
	repo = "extra",
	version = version,
	revision = "1",
	-- Electron's binaries stay as upstream ships them.
	debug = { strip = false },
	description = "Free and open source instant messaging and VoIP app for friends, groups and communities",
	long_description = [[
Fluxer is a free and open source application for text, voice and video chat, for friends, groups and communities.

- Messages with formatting, pictures and other files
- Voice and video calls, and sharing the screen
- Communities with their own channels
- Direct messages and group chats
- Custom emoji and reactions
]],
	screenshots = {
		{ url = "https://fluxer.com/static/img/screenshots-hero-1536w.241625e55fe54228.webp", caption = "A community on a computer and on a phone" },
	},
	categories = { "internet" },
	website = "https://fluxer.app",
	git = "https://github.com/fluxerapp/fluxer",
	-- Fluxer is AGPL-3.0-or-later; the Electron runtime it ships is MIT,
	-- with Chromium's licences (LICENSES.chromium.html in the bundle).
	license = "AGPL-3.0-or-later AND MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Fluxer Platform AB",
		website = "https://fluxer.app",
	},
	bins = { "fluxer" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	ci = {
		-- The web app (rspack), its WebAssembly crates, fluxer-ci and 11
		-- native modules in Rust.
		tags = {
			["linux-amd64"] = "saas-linux-large-amd64",
			linux = "saas-linux-large-amd64",
		},
		timeout = "5h",
	},
	types = { "source" },
	quiet = { "build" },
	-- Electron's own copies of FFmpeg, ANGLE, SwiftShader and the Vulkan
	-- loader and the app's native modules: other packages must not resolve
	-- those libraries to it.
	provides_exclude = { "^so:.*$" },
	-- Not ZoiOS-only: an Electron app, which runs on other systems too.
	-- There, the host provides its ZoiOS-only dependencies (their compat
	-- tables).
	tags = { "chat", "voip", "electron", "gui" },
	sources = {
		{
			url = "https://github.com/fluxerapp/fluxer/archive/refs/tags/fluxer-desktop-stable%40"
				.. version
				.. ".tar.gz",
			name = "fluxer-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
		{
			url = "https://registry.npmjs.org/pnpm/-/pnpm-" .. pnpm_version .. ".tgz",
			sha512 = pnpm_sha512,
			extract = "pnpm-" .. pnpm_version,
		},
		-- Unpacked by prepare() with unzip, which keeps the binaries' modes.
		{
			url = "https://github.com/electron/electron/releases/download/v"
				.. electron_version
				.. "/"
				.. electron_zip,
			sha256 = electron_sha256[farch],
			extract = false,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/coreutils",
					"zoi:@core/findutils",
					"zoi:@core/gcc",
					"zoi:@core/libfido2",
					"zoi:@core/llvm",
					"zoi:@core/llvm:clang",
					"zoi:@core/llvm:clang-libs",
					"zoi:@core/llvm:lld",
					"zoi:@core/nodejs",
					"zoi:@core/openssl",
					"zoi:@core/pkgconf",
					"zoi:@core/rust",
					"zoi:@core/rust:src",
					"zoi:@core/sed",
					"zoi:@core/systemd:libs",
					"zoi:@core/unzip",
					"zoi:@core/xz",
					"zoi:@main/pipewire:dev",
					"zoi:@main/rust/wasm-bindgen",
				},
			},
		},
	},
	-- The libraries Electron links and loads (as Arch Linux's electron), and
	-- those the native modules link: PipeWire (screen share audio), libudev
	-- (push-to-talk on input devices), libfido2 (security keys) and
	-- libstdc++ (hunspell).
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
			"zoi:@core/libfido2",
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
			"zoi:@main/at-spi2-core",
			"zoi:@main/cairo",
			"zoi:@main/cups:libs",
			"zoi:@main/gnome/gtk3",
			"zoi:@main/mesa",
			"zoi:@main/pango",
			"zoi:@main/pipewire:libs",
			"zoi:@main/xdg-utils",
		},
		optional = {
			"zoi:@core/libsecret: keep the login token in the Secret Service (GNOME Keyring, KeePassXC)",
			"zoi:@core/libva: hardware video decoding",
			"zoi:@core/speech-dispatcher: text to speech",
			"zoi:@main/hunspell-en: English spellcheck with the system dictionaries",
			"zoi:@main/kde/kwallet: keep the login token in KWallet on Plasma",
			"zoi:@main/libayatana-appindicator: the tray icon",
			"zoi:@main/libnotify: notifications",
			"zoi:@main/xdg-desktop-portal: screen sharing, global shortcuts and file dialogs on Wayland",
		},
	},
	test = {
		required = {
			"zoi:@core/grep",
		},
	},
})

-- Every shell step gets these: upstream's build settings for an offline
-- distribution build (PACKAGING.md), and the pnpm store, pnpm and cargo
-- caches in the build directory.
local env = {
	VER = version,
	PNPM_VER = pnpm_version,
	EVER = electron_version,
	FARCH = farch,
	UNPACKED = unpacked,
	ZIP = electron_zip,
	BUILD_CHANNEL = "stable",
	BUILD_VERSION = version,
	FLUXER_OFFLINE = "1",
	FLUXER_ALLOW_STOCK_ELECTRON = "1",
	FLUXER_LAUNCH_COMMAND = "fluxer",
	FLUXER_SYSTEM_LIBS = "1",
	ELECTRON_SKIP_BINARY_DOWNLOAD = "1",
	pnpm_config_pm_on_fail = "ignore",
	pnpm_config_trust_lockfile = "true",
	pnpm_config_verify_deps_before_run = "false",
	CI = "true",
}

-- The shell prelude every step shares: the caches, pnpm 11 on PATH, and
-- the wrapper that gives wasm32 compilations their standard library.
local prelude = [[
	w="$PWD"
	export CARGO_HOME="$w/cargo-home"
	export XDG_CACHE_HOME="$w/cache"
	export pnpm_config_store_dir="$w/pnpm-store"
	export PATH="$w/pnpm-bin:$PATH"
	export ZOI_WASM_SYSROOT="$w/wasm-sysroot"
	export RUSTC_WRAPPER="$w/tools/rustc-wasm-sysroot"
	rust_src=/usr/lib/rustlib/src/rust/library
]]

function prepare()
	-- The archive's top directory renamed to fluxer-src; Electron unpacked
	-- for electron-builder; the rustc wrapper for the wasm32 sysroot
	-- (files/rustc-wasm-sysroot.sh); pnpm 11 as `pnpm` (upstream's build
	-- runs it by name); then the npm packages of the desktop app and the
	-- web app exactly as pnpm-lock.yaml pins them, and the crates its and
	-- the standard library's Cargo.lock pin.
	sh.run(
		prelude
			.. [[
		set -- fluxer-fluxer-desktop-stable*/
		test "$#" = 1 && test -d "$1"
		mv "${1%/}" fluxer-src
		rm -rf electron-dist
		unzip -q "$ZIP" -d electron-dist
		test -x electron-dist/electron
		test "$(cat electron-dist/version)" = "$EVER"
		install -Dm755 "$PKGLUADIR/files/rustc-wasm-sysroot.sh" tools/rustc-wasm-sysroot
		mkdir -p pnpm-bin
		# By its own place: build() runs in another directory.
		printf '#!/bin/sh\nexec node "$(dirname "$0")/../pnpm-%s/package/bin/pnpm.mjs" "$@"\n' "$PNPM_VER" > pnpm-bin/pnpm
		chmod 755 pnpm-bin/pnpm
		test "$(pnpm --version)" = "$PNPM_VER"
		cd fluxer-src
		grep -q "\"electron\": \"$EVER\"" fluxer_desktop/package.json
		# This fills the store. build() installs from it: node_modules
		# remembers the directory it was made in.
		pnpm install --frozen-lockfile --ignore-scripts --filter 'fluxer_desktop...' --filter 'fluxer_app...'
		find . -name node_modules -type d -prune -exec rm -rf {} +
		cargo fetch --locked
		RUSTC_BOOTSTRAP=1 cargo fetch --locked --manifest-path "$rust_src/sysroot/Cargo.toml"
	]],
		env
	)
end

function build()
	-- A sysroot with the wasm32 standard library, built as Rust's bootstrap
	-- builds it, next to the system's host one.
	sh.run(
		prelude
			.. [[
		host="$(rustc -vV | sed -n 's/^host: //p')"
		mkdir -p "$ZOI_WASM_SYSROOT/lib/rustlib/wasm32-unknown-unknown/lib"
		ln -sfn "$(rustc --print sysroot)/lib/rustlib/$host" "$ZOI_WASM_SYSROOT/lib/rustlib/$host"
		RUSTC_BOOTSTRAP=1 __CARGO_DEFAULT_LIB_METADATA=zoi RUSTFLAGS=-Zforce-unstable-if-unmarked \
			cargo build --locked --offline --profile dist --features backtrace \
			--target wasm32-unknown-unknown --target-dir "$w/wasm-std" \
			--manifest-path "$rust_src/sysroot/Cargo.toml" \
			--message-format=json-render-diagnostics > wasm-std.json
		# Where cargo keeps the libraries is its own business (1.100 moved
		# them); its messages name every file.
		node -e '
			const fs = require("node:fs"), path = require("node:path");
			for (const line of fs.readFileSync("wasm-std.json", "utf8").split("\n")) {
				if (!line.startsWith("{")) continue;
				for (const f of JSON.parse(line).filenames ?? [])
					if (f.endsWith(".rlib") && f.includes("/wasm32-unknown-unknown/"))
						fs.copyFileSync(f, path.join(process.argv[1], path.basename(f)));
			}
		' "$ZOI_WASM_SYSROOT/lib/rustlib/wasm32-unknown-unknown/lib"
		for crate in core alloc std panic_abort compiler_builtins; do
			ls "$ZOI_WASM_SYSROOT/lib/rustlib/wasm32-unknown-unknown/lib/lib$crate"-*.rlib
		done
	]],
		env
	)
	-- PACKAGING.md's offline build: fluxer-ci, the native modules, the web
	-- app with its WebAssembly crates, the shell's bundles, then
	-- electron-builder with the pinned Electron.
	sh.run(
		prelude
			.. [[
		export NODE_ENV=production CARGO_NET_OFFLINE=true
		# Zoi's build flags are for this machine: clang refuses them for
		# wasm32, and RUSTFLAGS would hide the flags upstream sets for that
		# target. Under the host target's names only the native modules get
		# them.
		host="$(rustc -vV | sed -n 's/^host: //p' | tr - _)"
		export "CFLAGS_$host=${CFLAGS:-}" "CXXFLAGS_$host=${CXXFLAGS:-}"
		export "CARGO_TARGET_$(echo "$host" | tr a-z A-Z)_RUSTFLAGS=${RUSTFLAGS:-}"
		unset CFLAGS CXXFLAGS RUSTFLAGS
		cd fluxer-src
		pnpm install --offline --frozen-lockfile --filter 'fluxer_desktop...' --filter 'fluxer_app...'
		pnpm --filter fluxer_desktop package:dir \
			-c.electronDist="$w/electron-dist" -c.electronVersion="$EVER"
		test -x "fluxer_desktop/dist-electron/$UNPACKED/fluxer"
	]],
		env
	)
end

function package()
	sh.run(
		[[
		out="fluxer-src/fluxer_desktop/dist-electron/$UNPACKED"
		L="$ROOT/usr/lib/fluxer"
		install -dm755 "$L"
		cp -a --no-preserve=ownership "$out"/. "$L"/
		# velopack's modules for the other systems and architectures.
		find "$L/resources" -name 'velopack_nodeffi_*.node' ! -name "velopack_nodeffi_linux_${FARCH}_gnu.node" -delete
		chmod 4755 "$L/chrome-sandbox"
		install -Dm755 "$PKGLUADIR/files/fluxer.sh" "$ROOT/usr/bin/fluxer"
		install -Dm644 "$PKGLUADIR/files/app.fluxer.FluxerDesktop.desktop" \
			-t "$ROOT/usr/share/applications"
		# Upstream's icons, named after their size, as the icon name fluxer.
		found=0
		for icon in fluxer-src/fluxer_desktop/build_resources/icons-stable/[0-9]*x[0-9]*.png; do
			[ -f "$icon" ] || continue
			size="$(basename "$icon" .png)"
			install -Dm644 "$icon" "$ROOT/usr/share/icons/hicolor/$size/apps/fluxer.png"
			found=1
		done
		test "$found" = 1
	]],
		env
	)
	zlicense("fluxer-src/LICENSE")
	zlicense("fluxer-src/fluxer_desktop/dist-electron/" .. unpacked .. "/LICENSE.electron.txt")
	zlicense("fluxer-src/fluxer_desktop/dist-electron/" .. unpacked .. "/LICENSES.chromium.html")
end

function test()
	-- The packed app runs on the pinned Electron and carries the Linux
	-- native modules built here (upstream's 11), and the launcher and icons
	-- are in place.
	sh.run(
		[[
		L="$ROOT/usr/lib/fluxer"
		test -x "$L/fluxer"
		test -u "$L/chrome-sandbox"
		test -d "$L/resources"
		test "$(cat "$L/version")" = "$EVER"
		for m in linux-audio-capture linux-portals linux-notifications linux-evdev \
			linux-input-hook system-hunspell platform-info webauthn hardware-encoder \
			app-store gateway-socket; do
			find "$L/resources" -path "*/@fluxer/$m/*.node" | grep -q . || {
				echo "native module $m missing" >&2
				exit 1
			}
		done
		test -x "$ROOT/usr/bin/fluxer"
		ls "$ROOT"/usr/share/icons/hicolor/*/apps/fluxer.png > /dev/null
	]],
		env
	)
	return true
end
