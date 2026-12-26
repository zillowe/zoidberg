local version = ZOI.VERSION or "162.0.1"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Mozilla's source tarball. The hash is Mozilla's SHA512SUMS file for the
-- release (Arch Linux pins the same file by sha256, 7fd0dd43...), and the
-- tarball is checked against its signature by Mozilla's release key
-- (listed as valid by Arch Linux; the committed key is keys.openpgp.org's
-- copy).
local sha512 =
	"1346b00738c3e6ec2fc21203b1b82df9855b1642923cc05ac840d3af3d5301aba6ea44e1f85fd3bb21d6bfebe723a84415e748b93a993b4302820ec2b4ab5f1a"
local signing_keys = {
	"14F26682D0916CDD81E37B6D61B7B526D98F0353", -- Mozilla Software Releases
}

-- Firefox, as Arch Linux builds it: Mozilla's official branding (as Arch
-- Linux and most distributions ship it, with Mozilla's permission for
-- distribution builds), the release update channel without the updater
-- (updates come from Zoidberg), the system NSPR and NSS (NSS's built-in
-- root certificates, from @core/nss:ca-certificates through the system
-- libnssckbi), ALSA and JACK besides PulseAudio, the crash reporter,
-- Clang with lld, Rust SIMD, cross-language LTO (Rust uses the same system
-- LLVM as Clang), Arch Linux's patches (patches/: installing under the
-- remoting name; aho-corasick 1.1.5, which fixes a SIGILL on CPUs without
-- SSE4.1), its desktop file, symbolic icon and AppStream metadata (files/),
-- its preferences (system dictionaries, no default-browser check, the
-- GNOME Shell search provider) and the /usr/bin/firefox wrapper. The
-- WebAssembly sandbox for third-party libraries (RLBox: Graphite, Hunspell,
-- expat, ogg, Woff2 and others compiled to wasm with the WASI sysroot of
-- @main/wasi/libc, @main/wasi/compiler-rt, @main/wasi/libc++ and
-- @main/wasi/libc++abi, then back to C with wasm2c) is on, as Arch Linux.
-- As Arch Linux, libonnxruntime.so in Firefox's directory links the system
-- ONNX Runtime (@main/onnxruntime, optional), which Firefox loads at run
-- time for its local machine-learning features (smart tab groups and
-- others); Firefox 162 asks for its C API version 30, which ONNX Runtime
-- 1.32 provides.
-- Differences from Arch Linux:
--   * No PGO: Arch Linux builds with a profile it records separately by
--     running the browser under a display server (firefox-pgo-data);
--     Zoidberg's builds have neither the profile nor an X server to record
--     one. LTO stays on.
--   * No Google location and Safe Browsing API keys: they are issued to
--     each distribution and Zoidberg has none. Safe Browsing lists still
--     come through Mozilla's own proxy; geolocation needs a key and is off
--     unless a key or another provider is configured.
--   * mime-types (/etc/mime.types, an Arch Linux dependency) is not
--     packaged; Firefox falls back to its built-in and shared-mime-info
--     types.
--   * imake and yasm (Arch Linux makedepends) are not needed: nothing in
--     the build calls xmkmf, and NASM assembles the media libraries.
--   * mach does not install Python native packages from PyPI
--     (MACH_BUILD_PYTHON_NATIVE_PACKAGE_SOURCE=none instead of pip):
--     fetching from PyPI during the build would be unpinned.
--   * The language packs (Arch's firefox-i18n) are not packaged.
-- Not run: upstream's test suites (Arch Linux runs none either). test()
-- renders a page with the staged browser headless, checks its links and
-- that the sandboxed libraries were compiled through wasm.

metadata({
	name = "firefox",
	repo = "main",
	version = version,
	revision = "5",
	-- No link-time optimisation, as Arch Linux (options=(!lto)).
	build_flags = {
		cflags = { remove = { "-flto=auto", "-ffat-lto-objects" } },
		ldflags = { remove = { "-flto=auto" } },
	},
	debug = { sub_package = true },
	description = "Fast, Private & Safe Web Browser",
	website = "https://www.firefox.com/",
	git = "https://github.com/mozilla-firefox/firefox",
	license = "MPL-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Mozilla Foundation",
		website = "https://www.mozilla.org",
	},
	bins = { "firefox" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	ci = {
		-- Hours of C++ and Rust with cross-language LTO, and a link that
		-- needs most of the runner's memory.
		tags = {
			["linux-amd64"] = "saas-linux-2xlarge-amd64",
			linux = "saas-linux-2xlarge-amd64",
		},
		timeout = "5h",
	},
	types = { "source" },
	quiet = { "build" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "firefox" },
		hints = { dnf = "firefox", pacman = "firefox", apt = "firefox" },
	},
	tags = { "c++", "rust", "gui", "browser", "web", "gtk" },
	sources = {
		{
			url = "https://archive.mozilla.org/pub/firefox/releases/"
				.. version
				.. "/source/firefox-"
				.. version
				.. ".source.tar.xz",
			sha512 = sha512,
			sig = ".asc",
			keys = signing_keys,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/alsa/lib:dev",
					"zoi:@core/dbus",
					"zoi:@core/diffutils",
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/jack2:dev",
					"zoi:@core/libdrm",
					"zoi:@core/libxkbcommon",
					"zoi:@core/llvm",
					"zoi:@core/llvm:clang",
					"zoi:@core/llvm:lld",
					"zoi:@core/make",
					"zoi:@core/nasm",
					"zoi:@core/nodejs",
					"zoi:@core/nspr",
					"zoi:@core/nss",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/pulseaudio:dev",
					"zoi:@core/python",
					"zoi:@core/rust",
					"zoi:@core/unzip",
					"zoi:@core/wayland",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxcb:dev",
					"zoi:@core/xorg/libxcomposite:dev",
					"zoi:@core/xorg/libxdamage:dev",
					"zoi:@core/xorg/libxext:dev",
					"zoi:@core/xorg/libxfixes:dev",
					"zoi:@core/xorg/libxrandr:dev",
					"zoi:@core/xorg/libxss:dev",
					"zoi:@core/xorg/libxt:dev",
					"zoi:@main/at-spi2-core:dev",
					"zoi:@main/cairo:dev",
					"zoi:@main/gdk-pixbuf2:dev",
					"zoi:@main/gnome/gtk3:dev",
					"zoi:@main/libglvnd",
					"zoi:@main/mesa",
					"zoi:@main/pango:dev",
					"zoi:@main/rust/cbindgen",
					-- the WASI sysroot of the RLBox sandbox
					"zoi:@main/wasi/compiler-rt",
					"zoi:@main/wasi/libc",
					"zoi:@main/wasi/libc++",
					"zoi:@main/wasi/libc++abi",
					"zoi:@main/zip",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/alsa/lib",
			"zoi:@core/bash",
			"zoi:@core/dbus",
			-- loaded at run time for media decoding (libavcodec)
			"zoi:@core/ffmpeg:libs",
			"zoi:@core/fontconfig",
			"zoi:@core/freetype2",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/hicolor-icon-theme",
			"zoi:@core/nspr",
			"zoi:@core/nss",
			"zoi:@core/pulseaudio:libs",
			"zoi:@core/xorg/libx11",
			"zoi:@core/xorg/libxcb",
			"zoi:@core/xorg/libxcomposite",
			"zoi:@core/xorg/libxdamage",
			"zoi:@core/xorg/libxext",
			"zoi:@core/xorg/libxfixes",
			"zoi:@core/xorg/libxrandr",
			"zoi:@core/xorg/libxss",
			"zoi:@core/xorg/libxt",
			"zoi:@main/at-spi2-core",
			"zoi:@main/cairo",
			"zoi:@main/fonts/ttf-dejavu",
			"zoi:@main/gdk-pixbuf2",
			"zoi:@main/gnome/gtk3",
			"zoi:@main/pango",
		},
		optional = {
			"zoi:@core/networkmanager: location detection from the available Wi-Fi networks",
			"zoi:@core/speech-dispatcher: text-to-speech",
			"zoi:@main/hunspell: spell checking (with dictionaries in /usr/share/hunspell)",
			"zoi:@main/libnotify: notification integration",
			"zoi:@main/onnxruntime: local machine-learning features such as smart tab groups",
			"zoi:@main/xdg-desktop-portal: screen sharing and file choosers under Wayland",
		},
	},
})

local src = "firefox-" .. version
-- Firefox's install directory, and its distribution identity.
local appdir = "usr/lib/firefox"

function prepare()
	once.run("prepared", function()
		-- Arch Linux's patches and .mozconfig, without its PGO and API key
		-- lines, and its branding identity replaced by Zoidberg's.
		sh.run(
			[[
			cd "$SRC"
			for p in "$PKGLUADIR"/patches/*.patch; do
				patch -Np1 -i "$p"
			done
			mkdir -p ../mozbuild
			cat > .mozconfig <<END
ac_add_options --enable-application=browser
mk_add_options MOZ_OBJDIR=@TOPSRCDIR@/obj

ac_add_options --prefix=/usr
ac_add_options --enable-release
ac_add_options --enable-hardening
ac_add_options --enable-optimize
ac_add_options --enable-rust-simd
ac_add_options --enable-linker=lld
ac_add_options --disable-install-strip
ac_add_options --disable-bootstrap
ac_add_options --with-wasi-sysroot=/usr/share/wasi-sysroot

# Branding
ac_add_options --enable-official-branding
ac_add_options --enable-update-channel=release
ac_add_options --with-distribution-id=org.zillowe
ac_add_options --with-unsigned-addon-scopes=app,system
ac_add_options --allow-addon-sideload
export MOZILLA_OFFICIAL=1
export MOZ_APP_REMOTINGNAME=firefox

# System libraries
ac_add_options --with-system-nspr
ac_add_options --with-system-nss

# Features
ac_add_options --enable-alsa
ac_add_options --enable-jack
ac_add_options --enable-crashreporter
ac_add_options --disable-updater
ac_add_options --disable-tests

# LTO (Arch Linux also uses its PGO profile here)
ac_add_options --enable-lto=cross
END
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		-- Arch Linux's flags: _FORTIFY_SOURCE=2 (malloc_usable_size is
		-- used across the code base), no -fexceptions (it breaks the build,
		-- Mozilla bug 1896066), and more open files for the LTO link.
		sh.run(
			[[
			export CC=clang CXX=clang++
			export MACH_BUILD_PYTHON_NATIVE_PACKAGE_SOURCE=none
			export MOZBUILD_STATE_PATH="$PWD/mozbuild"
			export MOZ_BUILD_DATE="$(date -u${SOURCE_DATE_EPOCH:+d @$SOURCE_DATE_EPOCH} +%Y%m%d%H%M%S)"
			export MOZ_NOSPAM=1
			CFLAGS="${CFLAGS:-}"; CXXFLAGS="${CXXFLAGS:-}"
			CFLAGS="${CFLAGS/_FORTIFY_SOURCE=3/_FORTIFY_SOURCE=2}"
			CXXFLAGS="${CXXFLAGS/_FORTIFY_SOURCE=3/_FORTIFY_SOURCE=2}"
			CFLAGS="${CFLAGS/-fexceptions/}"
			CXXFLAGS="${CXXFLAGS/-fexceptions/}"
			export CFLAGS CXXFLAGS
			ulimit -n 4096
			cd "$SRC"
			./mach build --priority normal
		]],
			{ SRC = src }
		)
	end)
end

-- Arch Linux's preferences, as the distribution's defaults.
local vendor_js = [[
// Use LANG environment variable to choose locale
pref("intl.locale.requested", "");

// Use system-provided dictionaries
pref("spellchecker.dictionary_path", "/usr/share/hunspell");

// Disable default browser checking.
pref("browser.shell.checkDefaultBrowser", false);

// Don't disable extensions in the application directory
pref("extensions.autoDisableScopes", 11);

// Enable GNOME Shell search provider
pref("browser.gnome-search-provider.enabled", true);
]]

local distribution_ini = [[
[Global]
id=zoidberg
version=1.0
about=Mozilla Firefox for Zoidberg

[Preferences]
app.distributor=zoidberg
app.distributor.channel=firefox
app.partner.zoidberg=zoidberg
]]

local search_provider = [[
[Shell Search Provider]
DesktopId=firefox.desktop
BusName=org.mozilla.firefox.SearchProvider
ObjectPath=/org/mozilla/firefox/SearchProvider
Version=2
]]

function package()
	sh.run(
		[[
		cd "$SRC"
		export MOZBUILD_STATE_PATH="$BUILD_DIR/mozbuild"
		export MACH_BUILD_PYTHON_NATIVE_PACKAGE_SOURCE=none
		DESTDIR="$ROOT" ./mach install

		app="$ROOT/$APPDIR"
		test -x "$app/firefox"
		touch "$app/is-packaged-app"
		install -Dm644 /dev/stdin "$app/browser/defaults/preferences/vendor.js" <<< "$VENDOR_JS"
		install -Dm644 /dev/stdin "$app/distribution/distribution.ini" <<< "$DISTRIBUTION_INI"

		# Desktop icons and metadata, as Arch Linux installs them.
		for i in 16 22 24 32 48 64 128 256; do
			install -Dm644 "browser/branding/official/default$i.png" \
				"$ROOT/usr/share/icons/hicolor/${i}x${i}/apps/firefox.png"
		done
		install -Dm644 browser/branding/official/content/about-logo.png \
			"$ROOT/usr/share/icons/hicolor/192x192/apps/firefox.png"
		install -Dm644 browser/branding/official/content/about-logo@2x.png \
			"$ROOT/usr/share/icons/hicolor/384x384/apps/firefox.png"
		install -Dm644 browser/branding/official/content/about-logo.svg \
			"$ROOT/usr/share/icons/hicolor/scalable/apps/firefox.svg"
		install -Dm644 "$PKGLUADIR/files/firefox-symbolic.svg" -t "$ROOT/usr/share/icons/hicolor/symbolic/apps"
		install -Dm644 "$PKGLUADIR/files/firefox.desktop" -t "$ROOT/usr/share/applications"
		install -Dm644 "$PKGLUADIR/files/org.mozilla.firefox.metainfo.xml" -t "$ROOT/usr/share/metainfo"

		# A wrapper, so the program's path is the same however it is
		# started, which also replaces the duplicate firefox-bin (Mozilla
		# bug 658850).
		install -Dm755 /dev/stdin "$ROOT/usr/bin/firefox" <<'END'
#!/bin/sh
exec /usr/lib/firefox/firefox "$@"
END
		ln -srf "$ROOT/usr/bin/firefox" "$app/firefox-bin"

		# The system ONNX Runtime, which Firefox loads from its own directory
		# (as Arch Linux links it; dangling until @main/onnxruntime is
		# installed).
		ln -s ../libonnxruntime.so.1 "$app/libonnxruntime.so"

		# With a bundled NSS, the system's root certificates instead of its
		# own (not the case with --with-system-nss; kept as Arch Linux).
		if [ -e "$app/libnss3.so" ]; then
			ln -sf ../libnssckbi.so -t "$app"
		fi

		install -Dm644 /dev/stdin "$ROOT/usr/share/gnome-shell/search-providers/firefox.search-provider.ini" \
			<<< "$SEARCH_PROVIDER"
	]],
		{
			SRC = src,
			BUILD_DIR = BUILD_DIR,
			APPDIR = appdir,
			VENDOR_JS = vendor_js,
			DISTRIBUTION_INI = distribution_ini,
			SEARCH_PROVIDER = search_provider,
		}
	)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The staged browser reports its version, renders a page headless into
	-- a screenshot with a fresh profile, and links the system NSS and NSPR;
	-- the RLBox libraries were built as a WebAssembly module (rlbox.wasm in
	-- the build tree) and linked into libxul as wasm2c code (its w2c_rlbox_
	-- functions; the staged libxul is not stripped yet).
	sh.run(
		[[
		app="$ROOT/$APPDIR"
		"$app/firefox" --version | grep -qF "Mozilla Firefox $VER"
		w="$(mktemp -d "$PWD/firefox-test.XXXXXX")"
		mkdir "$w/profile"
		HOME="$w" MOZ_HEADLESS=1 MOZ_CRASHREPORTER_DISABLE=1 \
			timeout 300 "$app/firefox" --no-remote --profile "$w/profile" \
			--screenshot "$w/shot.png" --window-size=320,240 \
			'data:text/html,<body style="background:%23123456">Zoi</body>'
		head -c 8 "$w/shot.png" | od -An -tx1 | tr -d ' \n' | grep -qx '89504e470d0a1a0a'
		rm -rf "$w"
		readelf -d "$app/libxul.so" | grep -q 'NEEDED.*libnss3.so'
		readelf -d "$app/libxul.so" | grep -q 'NEEDED.*libnspr4.so'
		! test -e "$app/libnss3.so"
		test -L "$app/firefox-bin"
		test "$(readlink "$app/libonnxruntime.so")" = ../libonnxruntime.so.1
		grep -q '^id=zoidberg$' "$app/distribution/distribution.ini"
		head -c 4 "$SRC/obj/security/rlbox/rlbox.wasm" | od -An -tx1 | tr -d ' \n' | grep -qx '0061736d'
		readelf -Ws "$app/libxul.so" | grep -q 'w2c_rlbox_'
	]],
		{ APPDIR = appdir, VER = version, SRC = src }
	)
	return true
end
