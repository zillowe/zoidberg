local version = ZOI.VERSION or "1.27b"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Zen's source release (zen.source.tar.zst, a release asset): Zen's
-- engine/ directory after `surfer download` and `surfer import`, i.e.
-- Firefox's source tree with Zen's patches, Zen's own code, the generated
-- release branding and the language packs already in it, without a
-- top-level directory. No separate Firefox tarball is needed. Upstream
-- does not sign it and nobody publishes a sha512: this is the sha256 that
-- GitHub's release metadata lists for the asset (its `digest`).
local sha256 =
	"13f1ee61aca11540db32e0348b875794edf3ecdeb903c59e2d49e10ea884855d"
-- The Firefox release this Zen release is built on (surfer.json's
-- version.version at the tag), shown in Zen's about dialog. Update it with
-- the version.
local firefox_version = "162.0.1"

-- Zen Browser, built from source the way @main/firefox builds Firefox (the
-- same Firefox release, toolchain and .mozconfig), with Zen's settings
-- from Terra's zen-browser spec and Zen's own release mozconfig
-- (configs/common/mozconfig, configs/linux/mozconfig): Zen's release
-- branding and app name ("zen", installed in /usr/lib/zen), the release
-- update channel without the updater (updates come from Zoidberg; the
-- policy DisableAppUpdate also hides it), no crash reporter (Zen's builds
-- have none, and Zen's package manifest leaves it out), Mozilla's
-- telemetry reporting off (MOZ_TELEMETRY_REPORTING, and the policy
-- DisableTelemetry), no default-browser check, unsigned add-ons in the
-- app and system scopes, the system NSPR and NSS, ALSA and JACK besides
-- PulseAudio, Clang with lld, Rust SIMD, cross-language LTO, and the
-- WebAssembly sandbox for third-party libraries (RLBox, through the WASI
-- sysroot of @main/wasi-*), as @main/firefox. The language packs that the
-- source release carries are built in (Terra's multi-locale package);
-- the language follows LANG. @main/firefox's patches apply unchanged (Zen
-- touches none of their files): installing under the remoting name, and
-- aho-corasick 1.1.5 (a SIGILL on CPUs without SSE4.1).
-- Installed as Terra installs it: upstream's desktop file (with its
-- translations) and AppStream metadata under the app ID
-- app.zen_browser.zen, the release branding's icons, /usr/bin/zen (a
-- launcher that reads ~/.config/zen-flags.conf, as the AUR's packages do)
-- and /usr/bin/zen-browser. The GNOME Shell search provider is on, as in
-- @main/firefox.
-- Differences from Terra:
--   * The RLBox sandbox is on (Fedora has no WASI sysroot; Zoidberg has).
--   * No Fedora NSS patch (SHA-1 in add-on signatures): Zoidberg's NSS
--     has no crypto policy that disallows it, as Arch Linux's.
--   * Only the system NSPR and NSS, as @main/firefox and Arch Linux; the
--     other media and compression libraries are Firefox's own.
--   * No Widevine (EME): it downloads Google's proprietary module.
--   * A debug sub-package, as @main/firefox.
-- Differences from Zen's own builds: no PGO (as @main/firefox: Zen's
-- profile comes from its own CI), cross-language thin LTO instead of full,
-- the system NSPR and NSS, no Google or Mozilla API keys (issued to Zen;
-- Safe Browsing lists still come through Mozilla's proxy, geolocation is
-- off unless configured), and no clang plugin (static analysis only).
-- Not run: upstream's test suites (Terra runs none either). test() renders
-- a page with the staged browser headless, checks its links, the policies,
-- the built-in language packs and that the sandboxed libraries were
-- compiled through wasm.

metadata({
	name = "zen-browser",
	repo = "main",
	version = version,
	revision = "1",
	-- No link-time optimisation: Firefox sets up its own LTO.
	build_flags = {
		cflags = { remove = { "-flto=auto", "-ffat-lto-objects" } },
		ldflags = { remove = { "-flto=auto" } },
	},
	debug = { sub_package = true },
	description = "Calm and private web browser that is built on Firefox",
	screenshots = {
		{ url = "https://raw.githubusercontent.com/zen-browser/flatpak/30b2d4b17760cc294fc203352c9bd674cf089da0/assets/browser.png", caption = "Tabs at the side" },
		{ url = "https://raw.githubusercontent.com/zen-browser/flatpak/30b2d4b17760cc294fc203352c9bd674cf089da0/assets/browser-splitview.png", caption = "Two pages next to each other" },
	},
	website = "https://zen-browser.app",
	git = "https://github.com/zen-browser/desktop",
	license = "MPL-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Zen Browser contributors",
		website = "https://zen-browser.app",
	},
	bins = { "zen", "zen-browser" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	ci = {
		-- Firefox's hours of C++ and Rust with cross-language LTO, then
		-- the language packs.
		tags = {
			["linux-amd64"] = "saas-linux-2xlarge-amd64",
			linux = "saas-linux-2xlarge-amd64",
		},
		timeout = "6h",
	},
	types = { "source" },
	quiet = { "build" },
	zoios = true,
	tags = { "c++", "rust", "gui", "browser", "web", "gtk", "firefox", "privacy" },
	sources = {
		{
			url = "https://github.com/zen-browser/desktop/releases/download/"
				.. version
				.. "/zen.source.tar.zst",
			name = "zen-" .. version .. ".source.tar.zst",
			sha256 = sha256,
			extract = "zen-" .. version,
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
					-- test(): the desktop file
					"zoi:@main/desktop-file-utils",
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
			-- the launcher reads zen-flags.conf with it
			"zoi:@core/sed",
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
			"zoi:@main/xdg-desktop-portal: screen sharing and file choosers under Wayland",
		},
	},
})

local src = "zen-" .. version
-- Zen's install directory (its remoting name, with the first patch).
local appdir = "usr/lib/zen"
-- The desktop file's name and the icons' name.
local appid = "app.zen_browser.zen"

function prepare()
	once.run("prepared", function()
		-- @main/firefox's patches and .mozconfig, with Zen's branding and
		-- release settings (Terra's and Zen's mozconfig) in place of
		-- Mozilla's official branding.
		sh.run(
			[[
			cd "$SRC"
			for p in "$PKGLUADIR"/patches/*.patch; do
				patch -Np1 -i "$p"
			done
			test -f browser/branding/release/default128.png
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
ac_add_options --disable-elf-hack
ac_add_options --disable-install-strip
ac_add_options --disable-bootstrap
ac_add_options --disable-geckodriver
ac_add_options --with-wasi-sysroot=/usr/share/wasi-sysroot

# Branding (Zen's configs/common/mozconfig)
ac_add_options --with-branding=browser/branding/release
ac_add_options --with-app-name=zen
ac_add_options --with-app-basename=Zen
ac_add_options --enable-update-channel=release
ac_add_options --with-distribution-id=app.zen-browser
ac_add_options --with-l10n-base=\$topsrcdir/browser/locales
ac_add_options --with-unsigned-addon-scopes=app,system
ac_add_options --allow-addon-sideload
export MOZ_APP_BASENAME=Zen
export MOZ_APP_REMOTINGNAME=zen
export MOZILLA_OFFICIAL=1
export MOZ_REQUIRE_SIGNING=
export ZEN_FIREFOX_VERSION=$FIREFOX_VERSION

# Telemetry reporting off. MOZ_DATA_REPORTING, MOZ_SERVICES_HEALTHREPORT
# and MOZ_NORMANDY are implied by browser/moz.configure and stay; Zen's
# preferences and the DisableTelemetry policy turn them off.
ac_add_options MOZ_TELEMETRY_REPORTING=

# System libraries
ac_add_options --with-system-nspr
ac_add_options --with-system-nss

# Features
ac_add_options --enable-alsa
ac_add_options --enable-jack
ac_add_options --disable-crashreporter
ac_add_options --disable-updater
ac_add_options --disable-tests

# LTO (Zen's own x86_64 builds also use their PGO profile here)
ac_add_options --enable-lto=cross
END
		]],
			{ SRC = src, FIREFOX_VERSION = firefox_version }
		)
	end)
end

function build()
	once.run("built", function()
		-- @main/firefox's flags (Arch Linux's): _FORTIFY_SOURCE=2
		-- (malloc_usable_size is used across the code base), no
		-- -fexceptions (it breaks the build, Mozilla bug 1896066), and
		-- more open files for the LTO link. Then the language packs that
		-- the source release carries (every browser/locales directory but
		-- en-US), packaged into the build as Terra does.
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
			locales=""
			for d in browser/locales/*/; do
				l="$(basename "$d")"
				[ "$l" = en-US ] || locales="$locales $l"
			done
			test -n "$locales"
			echo "$locales" > ../locales.txt
			./mach package-multi-locale --locales $locales
		]],
			{ SRC = src }
		)
	end)
end

-- Terra's and @main/firefox's preferences, as the distribution's defaults.
local vendor_js = [[
// Use LANG environment variable to choose locale
pref("intl.locale.requested", "");

// Use system-provided dictionaries
pref("spellchecker.dictionary_path", "/usr/share/hunspell");

// Zoi updates the browser: the internal updater stays off.
pref("app.update.auto", false);
pref("app.update.enabled", false);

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
about=Zen Browser for Zoidberg

[Preferences]
app.distributor=zoidberg
app.distributor.channel=zen-browser
app.partner.zoidberg=zoidberg
]]

-- The D-Bus name follows the remoting name ("zen").
local search_provider = [[
[Shell Search Provider]
DesktopId=app.zen_browser.zen.desktop
BusName=org.mozilla.zen.SearchProvider
ObjectPath=/org/mozilla/zen/SearchProvider
Version=2
]]

function package()
	sh.run(
		[[
		cd "$SRC"
		export MOZBUILD_STATE_PATH="$BUILD_DIR/mozbuild"
		export MACH_BUILD_PYTHON_NATIVE_PACKAGE_SOURCE=none
		MOZ_CHROME_MULTILOCALE="$(cat ../locales.txt)"
		export MOZ_CHROME_MULTILOCALE
		DESTDIR="$ROOT" ./mach install

		app="$ROOT/$APPDIR"
		test -x "$app/zen"
		touch "$app/is-packaged-app"
		install -Dm644 /dev/stdin "$app/browser/defaults/preferences/vendor.js" <<< "$VENDOR_JS"
		install -Dm644 /dev/stdin "$app/distribution/distribution.ini" <<< "$DISTRIBUTION_INI"
		install -Dm644 "$PKGLUADIR/files/policies.json" -t "$app/distribution"
		# No updater is built; nothing of it is left behind.
		rm -f "$app/updater" "$app/updater.ini" "$app/update-settings.ini"

		# Desktop icons and metadata, under the app ID.
		for i in 16 22 24 32 48 64 128 256; do
			install -Dm644 "browser/branding/release/default$i.png" \
				"$ROOT/usr/share/icons/hicolor/${i}x${i}/apps/$APPID.png"
		done
		install -Dm644 browser/branding/release/content/about-logo.png \
			"$ROOT/usr/share/icons/hicolor/192x192/apps/$APPID.png"
		install -Dm644 browser/branding/release/content/about-logo@2x.png \
			"$ROOT/usr/share/icons/hicolor/384x384/apps/$APPID.png"
		install -Dm644 browser/branding/release/content/about-logo.svg \
			"$ROOT/usr/share/icons/hicolor/scalable/apps/$APPID.svg"
		install -Dm644 "$PKGLUADIR/files/$APPID.desktop" -t "$ROOT/usr/share/applications"
		install -Dm644 "$PKGLUADIR/files/$APPID.metainfo.xml" -t "$ROOT/usr/share/metainfo"

		# The launcher, in place of mach's symbolic link, so the program's
		# path is the same however it is started; it also replaces the
		# duplicate zen-bin (Mozilla bug 658850). zen-browser is the name
		# the AUR's and Terra's packages use.
		rm -f "$ROOT/usr/bin/zen"
		install -Dm755 "$PKGLUADIR/files/zen.sh" "$ROOT/usr/bin/zen"
		ln -sf zen "$ROOT/usr/bin/zen-browser"
		ln -srf "$ROOT/usr/bin/zen" "$app/zen-bin"

		install -Dm644 /dev/stdin "$ROOT/usr/share/gnome-shell/search-providers/zen.search-provider.ini" \
			<<< "$SEARCH_PROVIDER"
	]],
		{
			SRC = src,
			BUILD_DIR = BUILD_DIR,
			APPDIR = appdir,
			APPID = appid,
			VENDOR_JS = vendor_js,
			DISTRIBUTION_INI = distribution_ini,
			SEARCH_PROVIDER = search_provider,
		}
	)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The staged browser reports its name, renders a page headless into a
	-- screenshot with a fresh profile, and links the system NSS and NSPR;
	-- the policies and the German language pack (one of those built in)
	-- are there; the desktop file is valid; the RLBox libraries were built
	-- as a WebAssembly module (rlbox.wasm in the build tree) and linked
	-- into libxul as wasm2c code (its w2c_rlbox_ functions; the staged
	-- libxul is not stripped yet).
	sh.run(
		[[
		app="$ROOT/$APPDIR"
		"$app/zen" --version | grep -qi zen
		w="$(mktemp -d "$PWD/zen-test.XXXXXX")"
		mkdir "$w/profile"
		HOME="$w" MOZ_HEADLESS=1 \
			timeout 300 "$app/zen" --no-remote --profile "$w/profile" \
			--screenshot "$w/shot.png" --window-size=320,240 \
			'data:text/html,<body style="background:%23123456">Zoi</body>'
		head -c 8 "$w/shot.png" | od -An -tx1 | tr -d ' \n' | grep -qx '89504e470d0a1a0a'
		rm -rf "$w"
		readelf -d "$app/libxul.so" | grep -q 'NEEDED.*libnss3.so'
		readelf -d "$app/libxul.so" | grep -q 'NEEDED.*libnspr4.so'
		! test -e "$app/libnss3.so"
		! test -e "$app/updater"
		test -L "$app/zen-bin"
		grep -q '^id=zoidberg$' "$app/distribution/distribution.ini"
		grep -q '"DisableAppUpdate": true' "$app/distribution/policies.json"
		unzip -p "$app/omni.ja" res/multilocale.txt | grep -qw de
		desktop-file-validate "$ROOT/usr/share/applications/$APPID.desktop"
		test -f "$ROOT/usr/share/icons/hicolor/128x128/apps/$APPID.png"
		head -c 4 "$SRC/obj/security/rlbox/rlbox.wasm" | od -An -tx1 | tr -d ' \n' | grep -qx '0061736d'
		readelf -Ws "$app/libxul.so" | grep -q 'w2c_rlbox_'
	]],
		{ APPDIR = appdir, APPID = appid, SRC = src }
	)
	return true
end
