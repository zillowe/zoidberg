local version = ZOI.VERSION or "0.1.18"
local sh = REQUIRE("sh")
-- Upstream publishes no source tarball or signature, and nobody publishes
-- a hash of GitHub's archive of the tag (Terra builds it online;
-- the AUR has only -bin and -git packages).
-- The hash is of our own download: the commit in the tar's header is the
-- tag's (54edf6af83e72fefa86c2977afdd762b9075101c), and the archive's files
-- equal a clone of that commit.
local sha512 = "f4eafb6b032a68d6618fa61202cadb45ad1ef67a56c898c5d164157bfbb88ae82e023b0a283c771f0035ba80041a90f38c05c3b6bea8d0a0d5e5538a3e332a4e"

-- A source build in the extra tier with prebuilt components (Zoidberg
-- guidelines, 3.4), as Terra's t3code builds it: upstream's packaging
-- script (scripts/build-desktop-artifact.ts) builds the desktop app, the
-- server and the web UI from the npm packages upstream's pnpm-lock.yaml
-- pins (each checked against its integrity hash by `pnpm install
-- --frozen-lockfile`), the three Rust helpers (resource monitor, KDE and
-- Hyprland screenshot helpers; crates from their Cargo.lock files, `cargo
-- fetch --locked`) and the C browser secret helper (libsecret), then packs
-- them with electron-builder. It stays in extra because Electron is
-- upstream's binary: Zoidberg does not build Chromium.
--
-- Upstream's script installs the packed app's production dependencies
-- (the server's runtime externals and the desktop's native packages) in a
-- staging directory without a lockfile, from the registry. Here prepare()
-- writes that staging manifest with the script's own functions
-- (files/zoi-stage-manifest.ts), resolves it with upstream's lockfile as
-- the starting point, and stops unless every package it resolves is one
-- pnpm-lock.yaml pins with the same integrity hash
-- (files/verify-stage-lock.mjs); build() then installs exactly that,
-- offline (patches/0002).
--
-- Electron is the release apps/desktop/package.json pins (44.13.3), pinned
-- by the sha256 Electron's SHASUMS256.txt lists for it and given to
-- electron-builder as electronDist; its Node headers (pinned by the
-- SHASUMS256.txt of Electron's headers server) build node-pty
-- 1.2.0-beta.15 from source when the stage installs. These come prebuilt:
--
-- * Electron itself, and its FFmpeg, ANGLE, SwiftShader and Vulkan loader
--   copies.
-- * Shipped, from the npm packages the lockfile pins (the x64 ones):
--   - @napi-rs/keyring-linux-x64-gnu 1.3.0 (Rust; the system keyring);
--   - @crowecawcaw/xa11y-linux-x64-gnu 0.15.4 (Rust; accessibility tree);
--   - @yuuang/ffi-rs-linux-x64-gnu 1.3.7 (Rust; FFI);
--   - koffi 3.3.6 and 3.3.8 (@koromix/koffi-linux-x64, C++; FFI);
--   - @ff-labs/fff-bin-linux-x64-gnu 0.11.0 (Rust; file search);
--   - @transcribe-cpp/linux-x64-cpu-vulkan 0.6.0 (whisper.cpp; dictation);
--   - onnxruntime-node 1.31.1 (ONNX Runtime; dictation cleanup);
--   - @cursor/sdk-linux-x64 1.7.0 (the Cursor agent's helpers: ripgrep,
--     its sandbox helper and tree-sitter).
-- * Used only while building, not shipped: Vite+ (vp, Rust), esbuild,
--   rolldown, oxc, Lightning CSS, Tailwind's oxide, sharp and the other
--   native build tools from npm, and electron-builder's app-builder-bin.
--
-- T3 Connect (signing in to use T3 Code from other devices) needs the
-- public Clerk and relay settings upstream's release builds compile in;
-- they are set as Terra sets them. patches/0001 (Terra's) drops the glibc
-- ceiling upstream's Ubuntu-based release check enforces.
local electron_version = "44.13.3"
local electron_sha256 = {
	x64 = "a0d99f3d753967b721265ecdd6d53ce57877604add9e63e345559a22e5d28bf2",
	arm64 = "a9c55e445ee628367439ce7e958d8ad391207d4fa81f7ba631c0eedded9e147e",
}
local headers_sha256 = "8d0a82c9e0deb2a4b4f8b5ba85e55bf0b067623440464cab392059e3aa3828dd"
-- Upstream's (electron-builder's and Node's) architecture names.
local tarch = ({ amd64 = "x64", arm64 = "arm64" })[SYSTEM.ARCH] or "x64"
local unpacked = tarch == "x64" and "linux-unpacked" or "linux-arm64-unpacked"
local electron_zip = "electron-v" .. electron_version .. "-linux-" .. tarch .. ".zip"
--
-- Installed as upstream's Debian package lays it out, with the app in
-- /usr/lib/t3code and a /usr/bin/t3code launcher (files/t3code.sh) that
-- adds the flags in t3code-flags.conf and runs T3 Code as a Wayland client
-- on Wayland; a desktop file (files/t3code.desktop, as electron-builder
-- writes it for the .deb), icons from the 1024 px brand icon, and
-- upstream's AppStream metadata. chrome-sandbox is setuid root as
-- electron-builder's own packages make it on systems without unprivileged
-- user namespaces; with them, Chromium sandboxes itself without it.

metadata({
	name = "t3code",
	repo = "extra",
	version = version,
	revision = "1",
	-- Electron's and the npm packages' binaries stay as upstream ships them.
	debug = { strip = false },
	-- No link-time optimisation: node-pty is the only C++ built here, and
	-- pnpm builds it in a directory with a "=" in its name, which the
	-- makefile GCC writes for -flto=auto cannot have.
	build_flags = {
		cflags = { remove = { "-flto=auto", "-ffat-lto-objects" } },
		cxxflags = { remove = { "-flto=auto", "-ffat-lto-objects" } },
		ldflags = { remove = { "-flto=auto" } },
	},
	description = "Desktop GUI for coding agents",
	screenshots = {
		{ url = "https://raw.githubusercontent.com/pingdotgg/t3code/v" .. version .. "/apps/marketing/src/assets/app-desktop.webp", caption = "A project with a coding agent" },
	},
	website = "https://t3.codes",
	git = "https://github.com/pingdotgg/t3code",
	-- T3 Code is MIT, as is the Electron runtime it ships (with Chromium's
	-- licences, LICENSES.chromium.html in the bundle).
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "T3 Tools and the T3 Code contributors",
		website = "https://t3.codes",
	},
	bins = { "t3code" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	ci = {
		-- A large pnpm monorepo (desktop, server, web UI), three Rust
		-- helpers and electron-builder.
		tags = {
			["linux-amd64"] = "saas-linux-2xlarge-amd64",
			linux = "saas-linux-2xlarge-amd64",
		},
		timeout = "5h",
	},
	types = { "source" },
	quiet = { "build" },
	-- Electron's own copies of FFmpeg, ANGLE, SwiftShader and the Vulkan
	-- loader and the app's native Node modules: other packages must not
	-- resolve those libraries to it.
	provides_exclude = { "^so:.*$" },
	-- Prebuilt native modules for musl systems, which never load here.
	requires_exclude = { "libc.musl*", "ld-musl*" },
	-- Not ZoiOS-only: an Electron app, which runs on other systems too.
	-- There, the host provides its ZoiOS-only dependencies (their compat
	-- tables).
	tags = { "ai", "agent", "coding", "electron", "gui" },
	sources = {
		{
			url = "https://github.com/pingdotgg/t3code/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "t3code-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
		-- Unpacked by prepare() with unzip, which keeps the binaries' modes.
		{
			url = "https://github.com/electron/electron/releases/download/v"
				.. electron_version
				.. "/"
				.. electron_zip,
			sha256 = electron_sha256[tarch],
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

-- The libraries Electron links and loads (as Arch Linux's electron), and
-- those upstream's Debian package depends on (libnotify, libsecret,
-- libuuid, libXss, libXtst). The build runs the packed app (as Node, to
-- prepare the server's compile cache and check the bundle), so it needs
-- them too.
local electron_libs = {
	"zoi:@core/alsa/lib",
	"zoi:@core/dbus",
	"zoi:@core/expat",
	"zoi:@core/gcc:libgcc",
	"zoi:@core/gcc:libstdc++",
	"zoi:@core/glib2",
	"zoi:@core/glibc",
	"zoi:@core/libdrm",
	"zoi:@core/libsecret",
	"zoi:@core/libxkbcommon",
	"zoi:@core/nspr",
	"zoi:@core/nss",
	"zoi:@core/pulseaudio:libs",
	"zoi:@core/systemd:libs",
	"zoi:@core/util-linux:libs",
	"zoi:@core/xorg/libx11",
	"zoi:@core/xorg/libxcb",
	"zoi:@core/xorg/libxcomposite",
	"zoi:@core/xorg/libxdamage",
	"zoi:@core/xorg/libxext",
	"zoi:@core/xorg/libxfixes",
	"zoi:@core/xorg/libxrandr",
	"zoi:@core/xorg/libxss",
	"zoi:@core/xorg/libxtst",
	"zoi:@main/at-spi2-core",
	"zoi:@main/cairo",
	"zoi:@main/cups:libs",
	"zoi:@main/gnome/gtk3",
	"zoi:@main/libnotify",
	"zoi:@main/mesa",
	"zoi:@main/pango",
}

local build_tools = {
	"zoi:@core/binutils",
	"zoi:@core/coreutils",
	"zoi:@core/findutils",
	"zoi:@core/gcc",
	"zoi:@core/glib2:dev",
	"zoi:@core/make",
	"zoi:@core/nodejs",
	"zoi:@core/patch",
	"zoi:@core/pkgconf",
	"zoi:@core/python",
	"zoi:@core/rust",
	"zoi:@core/sed",
	"zoi:@core/unzip",
	"zoi:@main/imagemagick",
	"zoi:@main/pnpm",
}
for _, lib in ipairs(electron_libs) do
	table.insert(build_tools, lib)
end

local runtime = { "zoi:@core/hicolor-icon-theme", "zoi:@main/xdg-utils" }
for _, lib in ipairs(electron_libs) do
	table.insert(runtime, lib)
end

dependencies({
	build = {
		types = {
			source = {
				required = build_tools,
			},
		},
	},
	runtime = {
		required = runtime,
		optional = {
			"zoi:@core/git: version control in the projects the agents work on",
			"zoi:@extra/claude-code: the Claude Code agent",
		},
	},
	test = {
		required = {
			"zoi:@core/grep",
		},
	},
})

local src = "t3code-" .. version
-- Every shell step gets these: the desktop artifact script's settings
-- (Terra's, with the unpacked app as the target), the public T3 Connect
-- settings upstream's releases compile in, and pnpm without its own
-- version switch (packageManager names pnpm 12.26.0; @main/pnpm is a
-- later 12).
local env = {
	VER = version,
	SRC = src,
	EVER = electron_version,
	TARCH = tarch,
	UNPACKED = unpacked,
	ZIP = electron_zip,
	T3CODE_DESKTOP_VERSION = version,
	T3CODE_DESKTOP_PLATFORM = "linux",
	T3CODE_DESKTOP_TARGET = "dir",
	T3CODE_DESKTOP_ARCH = tarch,
	T3CODE_CLERK_PUBLISHABLE_KEY = "pk_live_Y2xlcmsudDMuY29kZXMk",
	T3CODE_CLERK_JWT_TEMPLATE = "t3-relay",
	T3CODE_CLERK_CLI_OAUTH_CLIENT_ID = "hzxSgY2cH10sDU2r",
	T3CODE_RELAY_URL = "https://relay.t3.codes",
	ELECTRON_SKIP_BINARY_DOWNLOAD = "1",
	pnpm_config_pm_on_fail = "ignore",
	pnpm_config_verify_deps_before_run = "false",
	-- node-pty: otherwise its install script keeps the binary it brings.
	npm_config_build_from_source = "true",
	CI = "true",
}

-- The shell prelude every step shares: the pnpm store and the cargo and
-- pnpm caches in the build directory, Electron's headers for node-gyp, and
-- node-gyp (the lockfile's) on PATH for node-pty's install script.
local prelude = [[
	w="$PWD"
	export CARGO_HOME="$w/cargo-home"
	export XDG_CACHE_HOME="$w/cache"
	export pnpm_config_store_dir="$w/pnpm-store"
	export npm_config_nodedir="$(dirname "$(dirname "$(dirname "$(echo "$w"/electron-headers/*/include/node/node_api.h)")")")"
	export PATH="$w/tools:$PATH"
]]

function prepare()
	-- The patches; Electron unpacked for electron-builder; the monorepo's
	-- npm packages exactly as pnpm-lock.yaml pins them (without install
	-- scripts: node-pty, the only one the app needs, is built in the stage)
	-- and the Rust helpers' crates; node-gyp as a command; then the staged
	-- app's dependencies, resolved, checked against upstream's lockfile and
	-- put in the pnpm store for the offline install.
	sh.run(
		prelude
			.. [[
		cd "$SRC"
		for p in "$PKGLUADIR"/patches/*.patch; do
			patch -Np1 -i "$p"
		done
		cd "$w"
		rm -rf electron-dist
		unzip -q "$ZIP" -d electron-dist
		test -x electron-dist/electron
		test "$(cat electron-dist/version)" = "$EVER"
		test -f "$npm_config_nodedir/include/node/node_api.h"
		cd "$SRC"
		grep -q "\"electron\": \"$EVER\"" apps/desktop/package.json
		pnpm install --frozen-lockfile --ignore-scripts
		for m in resource-monitor kde-snap-shot hyprland-snap-shot; do
			cargo fetch --locked --manifest-path "native/$m/Cargo.toml"
		done
		gyp="$(echo node_modules/.pnpm/node-gyp@*/node_modules/node-gyp/bin/node-gyp.js | cut -d' ' -f1)"
		test -f "$gyp"
		mkdir -p "$w/tools"
		# By its own place: build() runs in another directory.
		printf '#!/bin/sh\nexec node "$(dirname "$0")/../%s/%s" "$@"\n' "$SRC" "$gyp" > "$w/tools/node-gyp"
		chmod 755 "$w/tools/node-gyp"
		install -m644 "$PKGLUADIR/files/zoi-stage-manifest.ts" scripts/zoi-stage-manifest.ts
		rm -rf "$w/t3-stage"
		node scripts/zoi-stage-manifest.ts "$w/t3-stage" "$TARCH"
		cp -a patches "$w/t3-stage/"
		cp pnpm-lock.yaml "$w/t3-stage/pnpm-lock.yaml"
		cd "$w/t3-stage"
		pnpm install --lockfile-only --no-frozen-lockfile
		node "$PKGLUADIR/files/verify-stage-lock.mjs" "$w/$SRC/pnpm-lock.yaml" pnpm-lock.yaml
		pnpm install --prod --frozen-lockfile --ignore-scripts
		rm -rf node_modules
	]],
		env
	)
end

function build()
	-- Upstream's packaging script: the bundles, the Rust and C helpers, the
	-- stage (installed offline from the checked lockfile, node-pty built
	-- against Electron's headers), then electron-builder with the pinned
	-- Electron; the unpacked app is copied to t3-out. Run through pnpm,
	-- which puts the workspace's tools (vp, electron-builder) on PATH.
	sh.run(
		prelude
			.. [[
		export CARGO_NET_OFFLINE=true
		export ZOI_T3CODE_STAGE_DIR="$w/t3-stage"
		export ZOI_T3CODE_ELECTRON_DIST="$w/electron-dist"
		export T3CODE_DESKTOP_OUTPUT_DIR="$w/t3-out"
		cd "$SRC"
		pnpm run dist:desktop:artifact
		test -x "$w/t3-out/$UNPACKED/t3code"
	]],
		env
	)
end

function package()
	sh.run(
		[[
		out="t3-out/$UNPACKED"
		L="$ROOT/usr/lib/t3code"
		install -dm755 "$L"
		cp -a --no-preserve=ownership "$out"/. "$L"/
		# As Terra: native modules for musl systems never load here.
		find "$L" -path '*musl*' -prune -exec rm -rf {} +
		chmod 4755 "$L/chrome-sandbox"
		install -Dm755 "$PKGLUADIR/files/t3code.sh" "$ROOT/usr/bin/t3code"
		install -Dm644 "$PKGLUADIR/files/t3code.desktop" "$ROOT/usr/share/applications/t3code.desktop"
		for s in 16 32 48 64 128 256 512; do
			d="$ROOT/usr/share/icons/hicolor/${s}x${s}/apps"
			install -dm755 "$d"
			magick "$SRC/assets/prod/black-universal-1024.png" -resize "${s}x${s}" "$d/t3code.png"
		done
		install -Dm644 "$SRC/apps/desktop/resources/linux/com.t3tools.t3code.metainfo.xml" \
			"$ROOT/usr/share/metainfo/com.t3tools.t3code.metainfo.xml"
	]],
		env
	)
	zlicense(src .. "/LICENSE")
	zlicense("t3-out/" .. unpacked .. "/LICENSE.electron.txt")
	zlicense("t3-out/" .. unpacked .. "/LICENSES.chromium.html")
end

function test()
	-- The packed app runs on the pinned Electron and carries node-pty built
	-- here and the Rust and C helpers; the launcher, icons and metadata
	-- are in place.
	sh.run(
		[[
		L="$ROOT/usr/lib/t3code"
		test -x "$L/t3code"
		test -u "$L/chrome-sandbox"
		test -f "$L/resources/app.asar"
		test "$(cat "$L/version")" = "$EVER"
		find "$L/resources" -path '*/node-pty/build/Release/pty.node' | grep -q .
		test -z "$(find "$L/resources" -path '*/node-pty/prebuilds/*' -name '*.node')"
		for h in resource-monitor/t3-resource-monitor kde-capture/t3-kde-snap-shot \
			hyprland-capture/t3-hyprland-snap-shot browser-secret/t3-browser-secret; do
			find "$L/resources" -path "*/$h" -type f | grep -q . || {
				echo "helper $h missing" >&2
				exit 1
			}
		done
		test -z "$(find "$L" -path '*musl*')"
		test -x "$ROOT/usr/bin/t3code"
		test -s "$ROOT/usr/share/icons/hicolor/512x512/apps/t3code.png"
		grep -q '<id>com.t3tools.t3code</id>' "$ROOT/usr/share/metainfo/com.t3tools.t3code.metainfo.xml"
	]],
		env
	)
	return true
end
