local version = ZOI.VERSION or "2.54.5"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The release tarball, pinned by Gentoo's Manifest (sha512); webkitgtk.org
-- publishes the same file's sha256 (006a84c9..., also Arch Linux's) in its
-- .sums file. Releases are signed, but 2.54.5 by Adrián Pérez de Castro's
-- DSA-1024 key (5AA3BC334FD7E3369E7C77B291C559DBE4C9123B), which Zoi's
-- verifier rejects; the pinned hash is the trust anchor. (Carlos Garcia
-- Campos' RSA key, 013A0127AC9C65B34FFA62526C1009B693975393, signs other
-- releases.)
local sha512 =
	"d9a2b20facc5f1456cf0c6b71f717dab34416819ace9b8d1d54f5405ed7fe60f827b478cd6783763c84e71e4a246437f4a2c86847f6b655cc04ef53dec148330"
local x86 = SYSTEM.ARCH == "amd64"

-- WebKitGTK, the web engine of GNOME (Epiphany, Evolution, Yelp, GNOME
-- Online Accounts...), built twice from one source as Arch Linux's
-- webkitgtk-6.0 and webkit2gtk-4.1 packages build it: the GTK 4 API
-- (webkitgtk-6.0) and the GTK 3 API (webkit2gtk-4.1), both with libsoup 3,
-- each with its JavaScriptCore library. Arch Linux's options: Clang and lld
-- (upstream's preferred compiler), the API reference (gi-docgen),
-- MiniBrowser, WebRTC (GStreamer's webrtcbin with librice), the bubblewrap
-- sandbox with xdg-dbus-proxy, JPEG XL, AVIF, WOFF2, hyphenation, gamepads
-- (libmanette), journald logging; speech synthesis (Flite, libspiel) and
-- libbacktrace are off, as in Arch Linux.
-- Differences from Arch Linux:
--   * The debug information is -g1 (line tables): full debug info for
--     WebKit takes more memory to link than the runner has, as core/llvm.
--   * The headers, .so links, pkg-config files and GIR files are in the
--     dev sub-packages.
-- Sub-packages:
--   main:      webkitgtk-6.0: libwebkitgtk-6.0, libjavascriptcoregtk-6.0,
--              the web, network and GPU processes, MiniBrowser, jsc,
--              WebKitWebDriver, typelibs and translations
--   dev:       its headers, .so links, pkg-config and GIR files
--   docs:      its API reference (Arch's webkitgtk-6.0-docs)
--   gtk3:      webkit2gtk-4.1: the same for GTK 3 (no WebKitWebDriver,
--              which only main ships, as Arch Linux)
--   gtk3-dev:  its headers, .so links, pkg-config and GIR files
--   gtk3-docs: its API reference (Arch's webkit2gtk-4.1-docs)
-- Not run: upstream's layout and API tests (they need a display, the
-- WebKit test fonts and a test HTTP server, and Arch Linux runs none).
-- test() runs the staged jsc and checks the libraries, processes and the
-- linked system libraries.

-- Each build: its build directory, API version, library names and the
-- library directory of its processes.
local apis = {
	gtk4 = {
		build = "build-gtk4",
		api = "6.0",
		webkit = "libwebkitgtk-6.0",
		jsc = "libjavascriptcoregtk-6.0",
		libexec = "usr/lib/webkitgtk-6.0",
		include = "usr/include/webkitgtk-6.0",
	},
	gtk3 = {
		build = "build-gtk3",
		api = "4.1",
		webkit = "libwebkit2gtk-4.1",
		jsc = "libjavascriptcoregtk-4.1",
		libexec = "usr/lib/webkit2gtk-4.1",
		include = "usr/include/webkitgtk-4.1",
	},
}
-- The build and part of it each sub-package holds.
local subs = {
	main = { "gtk4", "main" },
	dev = { "gtk4", "dev" },
	docs = { "gtk4", "docs" },
	gtk3 = { "gtk3", "main" },
	["gtk3-dev"] = { "gtk3", "dev" },
	["gtk3-docs"] = { "gtk3", "docs" },
}

metadata({
	name = "webkitgtk",
	repo = "main/gnome",
	version = version,
	revision = "1",
	-- No link-time optimisation: the link needs more memory than CI has.
	build_flags = {
		cflags = { remove = { "-flto=auto", "-ffat-lto-objects" } },
		ldflags = { remove = { "-flto=auto" } },
	},
	debug = { sub_package = true },
	description = "Web content engine for GTK",
	website = "https://webkitgtk.org/",
	git = "https://github.com/WebKit/WebKit",
	license = "LGPL-2.1-or-later AND LGPL-2.1-only AND BSD-2-Clause AND BSD-3-Clause AND MIT AND Apache-2.0 AND MPL-2.0 AND ICU AND ISC AND BSL-1.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The WebKitGTK team",
		website = "https://webkitgtk.org/",
	},
	sub_packages = { "main", "dev", "docs", "gtk3", "gtk3-dev", "gtk3-docs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "WebKitWebDriver" },
		dev = {},
		docs = {},
		gtk3 = {},
		["gtk3-dev"] = {},
		["gtk3-docs"] = {},
	},
	sub_provides = {
		main = { "libwebkitgtk-6.0.so", "libjavascriptcoregtk-6.0.so" },
		dev = {},
		docs = {},
		gtk3 = { "libwebkit2gtk-4.1.so", "libjavascriptcoregtk-4.1.so" },
		["gtk3-dev"] = {},
		["gtk3-docs"] = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	ci = {
		-- Two WebKit builds: hours of C++ on every core, and several GB of
		-- memory per link. The largest runner, with a longer job timeout.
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
	sub_compat = {
		main = {
			libs = { "libwebkitgtk-6.0.so.4", "libjavascriptcoregtk-6.0.so.1" },
			hints = { dnf = "webkitgtk6.0", pacman = "webkitgtk-6.0", apt = "libwebkitgtk-6.0-4" },
		},
		gtk3 = {
			libs = { "libwebkit2gtk-4.1.so.0", "libjavascriptcoregtk-4.1.so.0" },
			hints = { dnf = "webkit2gtk4.1", pacman = "webkit2gtk-4.1", apt = "libwebkit2gtk-4.1-0" },
		},
	},
	tags = { "c++", "library", "web", "browser-engine", "gtk", "gnome" },
	sources = {
		{
			url = "https://webkitgtk.org/releases/webkitgtk-" .. version .. ".tar.xz",
			sha512 = sha512,
		},
	},
})

-- What both builds link (Arch Linux's depends, less the GTK version).
local common_runtime = {
	"zoi:@core/bubblewrap",
	"zoi:@core/expat",
	"zoi:@core/fontconfig",
	"zoi:@core/freetype2",
	"zoi:@core/gcc:libatomic",
	"zoi:@core/gcc:libgcc",
	"zoi:@core/gcc:libstdc++",
	"zoi:@core/glib2",
	"zoi:@core/glibc",
	"zoi:@core/harfbuzz",
	"zoi:@core/harfbuzz:icu",
	"zoi:@core/icu",
	"zoi:@core/lcms2",
	"zoi:@core/libdrm",
	"zoi:@core/libgcrypt",
	"zoi:@core/libjpeg-turbo",
	"zoi:@core/libjxl",
	"zoi:@core/libpng",
	"zoi:@core/libseccomp",
	"zoi:@core/libsecret",
	"zoi:@core/libtasn1",
	"zoi:@core/libwebp",
	"zoi:@core/libxml2",
	"zoi:@core/libxslt",
	"zoi:@core/openjpeg2",
	"zoi:@core/openssl",
	"zoi:@core/sqlite",
	"zoi:@core/systemd:libs",
	"zoi:@core/wayland",
	"zoi:@core/xorg/libx11",
	"zoi:@core/zlib",
	"zoi:@main/at-spi2-core",
	"zoi:@main/cairo",
	"zoi:@main/enchant",
	"zoi:@main/fonts/ttf-dejavu",
	"zoi:@main/gdk-pixbuf2",
	"zoi:@main/gnome/libmanette",
	"zoi:@main/gstreamer/gst-plugins-bad:libs",
	"zoi:@main/gstreamer/gst-plugins-base:libs",
	"zoi:@main/gstreamer",
	"zoi:@main/hyphen",
	"zoi:@main/libavif",
	"zoi:@main/libepoxy",
	"zoi:@main/libglvnd",
	"zoi:@main/librice",
	"zoi:@main/libsoup3",
	"zoi:@main/mesa",
	"zoi:@main/pango",
	"zoi:@main/woff2",
	"zoi:@main/xdg-dbus-proxy",
}
-- Arch Linux's optdepends of both.
local common_optional = {
	"zoi:@main/geoclue: geolocation",
	"zoi:@main/gstreamer/gst-libav: more media decoding (FFmpeg)",
	"zoi:@main/gstreamer/gst-plugins-bad: media decoding, WebRTC",
	"zoi:@main/gstreamer/gst-plugins-good: media decoding, WebRTC",
}

--- The common runtime dependencies and `extra`.
local function runtime_with(extra)
	local deps = {}
	for _, d in ipairs(common_runtime) do
		table.insert(deps, d)
	end
	for _, d in ipairs(extra) do
		table.insert(deps, d)
	end
	table.sort(deps)
	return { required = deps, optional = common_optional }
end

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bubblewrap",
					"zoi:@core/cmake",
					"zoi:@core/expat",
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					"zoi:@core/gcc",
					"zoi:@core/gi-docgen",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/gperf",
					"zoi:@core/harfbuzz",
					"zoi:@core/harfbuzz:icu",
					"zoi:@core/icu",
					"zoi:@core/lcms2:dev",
					"zoi:@core/libdrm",
					"zoi:@core/libgcrypt",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libjxl:dev",
					"zoi:@core/libpng",
					"zoi:@core/libseccomp",
					"zoi:@core/libsecret",
					"zoi:@core/libsysprof-capture",
					"zoi:@core/libtasn1",
					"zoi:@core/libwebp:dev",
					"zoi:@core/libxml2",
					"zoi:@core/libxslt",
					"zoi:@core/llvm",
					"zoi:@core/llvm:clang",
					"zoi:@core/llvm:lld",
					"zoi:@core/ninja",
					"zoi:@core/openjpeg2:dev",
					"zoi:@core/openssl",
					-- the bindings and code generators
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					-- JavaScriptCore's offlineasm (with the default gems)
					"zoi:@core/ruby",
					"zoi:@core/sqlite",
					"zoi:@core/systemd",
					"zoi:@core/systemd:libs",
					"zoi:@core/wayland",
					"zoi:@core/wayland-protocols",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/zlib",
					"zoi:@main/at-spi2-core:dev",
					"zoi:@main/cairo:dev",
					"zoi:@main/enchant:dev",
					"zoi:@main/gdk-pixbuf2:dev",
					"zoi:@main/gnome/gtk3:dev",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gnome/libmanette:dev",
					"zoi:@main/gstreamer/gst-plugins-bad",
					"zoi:@main/gstreamer/gst-plugins-bad:dev",
					"zoi:@main/gstreamer/gst-plugins-base:dev",
					"zoi:@main/gstreamer:dev",
					"zoi:@main/hyphen",
					"zoi:@main/libavif:dev",
					"zoi:@main/libepoxy",
					"zoi:@main/libglvnd",
					"zoi:@main/librice:dev",
					"zoi:@main/libsoup3:dev",
					"zoi:@main/mesa",
					"zoi:@main/pango:dev",
					"zoi:@main/unifdef",
					"zoi:@main/woff2",
					"zoi:@main/xdg-dbus-proxy",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = runtime_with({ "zoi:@main/gnome/gtk4" }),
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gnome/webkitgtk",
					"zoi:@main/libsoup3:dev",
				},
			},
			docs = {},
			gtk3 = runtime_with({ "zoi:@main/gnome/gtk3" }),
			["gtk3-dev"] = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/gnome/gtk3:dev",
					"zoi:@main/gnome/webkitgtk:gtk3",
					"zoi:@main/libsoup3:dev",
				},
			},
			["gtk3-docs"] = {},
		},
	},
})

local src = "webkitgtk-" .. version

-- The license texts of the bundled sources, gathered as Arch Linux does.
local license_file = "webkitgtk-LICENSE"

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			find Source \( -name 'COPYING*' -o -name 'LICENSE*' \) -print0 | sort -z |
				while IFS= read -r -d '' f; do
					echo "### $f ###"
					cat "$f"
					echo
				done > "../$LICENSE"
			test -s "../$LICENSE"
		]],
			{ SRC = src, LICENSE = license_file }
		)
	end)
end

function build()
	once.run("built", function()
		-- Arch Linux's flags: Clang with lld, _FORTIFY_SOURCE=2 (Skia
		-- calls malloc_usable_size) and, on x86, no CET (JIT code crashes
		-- with it). The debug information is reduced to line tables (-g1).
		sh.run(
			[[
			export CC=clang CXX=clang++
			export LDFLAGS="${LDFLAGS:-} -fuse-ld=lld"
			CFLAGS="${CFLAGS:-}"; CXXFLAGS="${CXXFLAGS:-}"
			CFLAGS="${CFLAGS/_FORTIFY_SOURCE=3/_FORTIFY_SOURCE=2}"
			CXXFLAGS="${CXXFLAGS/_FORTIFY_SOURCE=3/_FORTIFY_SOURCE=2}"
			CFLAGS="${CFLAGS/-g /-g1 }"
			CXXFLAGS="${CXXFLAGS/-g /-g1 }"
			if [ "$X86" = 1 ]; then
				CFLAGS="$CFLAGS -fcf-protection=none"
				CXXFLAGS="$CXXFLAGS -fcf-protection=none"
			fi
			export CFLAGS CXXFLAGS
			for api in gtk4 gtk3; do
				if [ "$api" = gtk4 ]; then gtk4=ON; else gtk4=OFF; fi
				cmake -S "$SRC" -B "build-$api" -G Ninja \
					-DCMAKE_BUILD_TYPE=Release \
					-DCMAKE_INSTALL_LIBDIR=lib \
					-DCMAKE_INSTALL_LIBEXECDIR=lib \
					-DCMAKE_INSTALL_PREFIX=/usr \
					-DCMAKE_SKIP_RPATH=ON \
					-DENABLE_DOCUMENTATION=ON \
					-DENABLE_MINIBROWSER=ON \
					-DENABLE_SPEECH_SYNTHESIS=OFF \
					-DENABLE_WEB_RTC=ON \
					-DPORT=GTK \
					-DUSE_FLITE=OFF \
					-DUSE_GTK4="$gtk4" \
					-DUSE_LIBBACKTRACE=OFF \
					-DUSE_SOUP2=OFF
				cmake --build "build-$api" -j"$(nproc)"
			done
		]],
			{ SRC = src, X86 = x86 and "1" or "0" }
		)
	end)
end

--- The files of the dev part of `a` (one of `apis`).
local function dev_files(a)
	return {
		a.include,
		"usr/lib/" .. a.webkit .. ".so",
		"usr/lib/" .. a.jsc .. ".so",
		"usr/lib/pkgconfig",
		"usr/share/gir-1.0",
	}
end

function package(args)
	local sub = (args and args.sub) or "main"
	local which = subs[sub]
	local a = apis[which[1]]
	local part = which[2]

	sh.run([[DESTDIR="$ROOT" cmake --install "$BUILD"]], { BUILD = a.build })
	if part == "main" then
		files.remove(dev_files(a))
		files.remove({ "usr/share/doc" })
		if which[1] == "gtk3" then
			-- As Arch Linux: WebKitWebDriver only in webkitgtk-6.0.
			files.remove({ "usr/bin" })
		end
	elseif part == "dev" then
		files.keep(dev_files(a))
	else
		files.keep({ "usr/share/doc" })
	end

	zlicense(license_file)
end

function test(args)
	local sub = (args and args.sub) or "main"
	local which = subs[sub]
	local a = apis[which[1]]
	local part = which[2]
	local env = {
		API = a.api,
		WEBKIT = a.webkit,
		JSC = a.jsc,
		LIBEXEC = a.libexec,
		INCLUDE = a.include,
		VER = version,
	}
	local checks = {
		-- The staged JavaScriptCore shell runs a script; the libraries,
		-- the processes and MiniBrowser are in place and link the system
		-- libraries the options ask for.
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			test "$("$ROOT/$LIBEXEC/jsc" -e 'print([1, 2, 3].map(x => x * 2).join(","))')" = 2,4,6
			for p in WebKitWebProcess WebKitNetworkProcess WebKitGPUProcess MiniBrowser; do
				test -x "$ROOT/$LIBEXEC/$p"
			done
			lib="$(echo "$ROOT"/usr/lib/"$WEBKIT".so.*.*)"
			test -e "$lib"
			test -e "$(echo "$ROOT"/usr/lib/"$JSC".so.*.*)"
			for l in libsoup-3.0 libgstwebrtc-1.0 librice-proto libhyphen libjxl libavif libwoff2dec libmanette-0.2 libenchant-2 libseccomp; do
				readelf -d "$lib" | grep -q "NEEDED.*$l" || { echo "not linked: $l" >&2; exit 1; }
			done
			ls "$ROOT"/usr/lib/girepository-1.0/JavaScriptCore-"$API".typelib >/dev/null
			ls "$ROOT"/usr/share/locale/*/LC_MESSAGES/WebKitGTK-"$API".mo >/dev/null
			! ls "$ROOT"/usr/lib/pkgconfig 2>/dev/null
		]],
		dev = [[
			test -d "$ROOT/$INCLUDE"
			for pc in "$ROOT"/usr/lib/pkgconfig/*.pc; do
				test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion "$(basename "$pc" .pc)")" = "$VER"
			done
			ls "$ROOT"/usr/share/gir-1.0/JavaScriptCore-"$API".gir >/dev/null
			test -L "$ROOT/usr/lib/$WEBKIT.so"
		]],
		docs = [[ls "$ROOT"/usr/share/doc/javascriptcoregtk-"$API"/index.html >/dev/null]],
	}
	sh.run(checks[part], env)
	if sub == "main" then
		sh.run([[test -x "$ROOT/usr/bin/WebKitWebDriver"]])
	end
	return true
end
