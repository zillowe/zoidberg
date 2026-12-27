local version = ZOI.VERSION or "151.3.24"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- CEF has no release tarballs or tags: a version is a commit on its
-- release branch (7922 for Chromium 151) and needs the exact Chromium
-- release its CHROMIUM_BUILD_COMPATIBILITY.txt names. The pair below is
-- the one Arch Linux's cef 151.3.24 and Fedora's cef build. GitHub's
-- archive of the commit: the hash matches Fedora's sources file (sha512).
local cef_commit = "2384915b7b1f0fe5ad1107e48d80c34e86b698d7"
local cef_sha512 =
	"411e6401f87021889cf9ddd1f059ab9314989c831a12cc0b9d1893935387197ae9266bef2c434611ecbddec19ff7cc7a724e5f9ca597caf7fc926f71ab8758de"
-- Google's Chromium release tarball, the "lite" one (without test data)
-- Arch Linux builds from; the hash is Google's published checksum file
-- next to it (chromium-<version>-lite.tar.xz.hashes, sha512). Arch Linux
-- pins the same file by sha256 (054ebe79...). Google signs nothing.
local chromium_version = "151.0.7922.174"
local chromium_sha512 =
	"0b329799b116fdc378027904c4c834ff3c50f11eedaad6df7c362271b41f59297c4e36d0e79c96f614304cdf362de6d1e70a08c417bd35207d1cb847262ca5b2"
-- The version's MINOR and PATCH parts: CEF computes them from git history,
-- which an archive lacks; written into VERSION.in instead (as Fedora does).
local cef_minor, cef_patch = version:match("^%d+%.(%d+)%.(%d+)$")

-- The Chromium Embedded Framework, built from source as Arch Linux's cef
-- 151.3.24 builds it (its PKGBUILD, patches/ and FindCEF.cmake): libcef
-- and the setuid sandbox helper, then CEF's minimal binary distribution,
-- installed in Arch Linux's layout so programs (obs-studio's browser
-- source) link the system CEF: the runtime in /usr/lib/cef, the headers in
-- /usr/include/cef, the libcef_dll C++ wrapper sources (programs build it
-- themselves, statically) in /usr/src/cef, and FindCEF.cmake for CMake.
-- Built with the system Clang, lld, compiler-rt and Rust (RUSTC_BOOTSTRAP,
-- as Arch Linux), Node.js, Java and Go linked into the places Chromium's
-- build expects its prebuilt copies, and Arch Linux's GN arguments: an
-- official build (ThinLTO, CFI) with symbol_level=0, proprietary codecs in
-- the bundled FFmpeg (as Arch Linux and @main/kde/qt6/webengine), PipeWire
-- WebRTC capture, PulseAudio, udev, VA-API (as Fedora's cef; Arch Linux
-- turns it off) for hardware video decoding; no GTK, Qt, CUPS, GIO,
-- Kerberos, libpci or remoting (Arch Linux's choices for CEF). System
-- libraries (Arch Linux's list): brotli, dav1d, flac, fontconfig,
-- freetype, harfbuzz, libdrm, libjpeg-turbo, libwebp, libxml2, libxslt,
-- OpenH264, Opus, minizip and zstd; the rest is Chromium's bundled copy, as
-- in Arch Linux (ICU among them: its data file ships in /usr/lib/cef).
-- Building from an archive instead of a git checkout, as Fedora does:
-- CEF's git helpers are replaced by ones that read .git-version files and
-- apply CEF's Chromium patches with patch(1), and VERSION.in carries the
-- version parts.
-- Differences from Arch Linux:
--   * GN is bootstrapped from the copy in Chromium's tarball
--     (tools/gn/bootstrap, as Fedora's bootstrap build does): GN is not
--     packaged.
--   * python-httplib2 (an Arch Linux makedepend) is not packaged; nothing
--     in a tarball build of CEF imports it (it is used by depot_tools'
--     network code).
-- The build needs a lot of memory and time: the largest runner, as
-- @main/kde/qt6/webengine. No debug sub-package (symbol_level=0, as Arch
-- Linux).
-- Not run: CEF's and Chromium's tests (Arch Linux runs none; they need a
-- display). test() checks the staged library's version and linked system
-- libraries, and builds the libcef_dll wrapper with a small client from
-- the dev files through FindCEF.cmake.
--   main: /usr/lib/cef (libcef.so, chrome-sandbox, ANGLE, SwiftShader,
--         V8 snapshot, resources, locales, ICU data)
--   dev:  the headers, the libcef_dll wrapper sources and FindCEF.cmake

metadata({
	name = "cef",
	repo = "main",
	version = version,
	revision = "2",
	-- No link-time optimisation, as Arch Linux (options=(!lto)).
	build_flags = {
		cflags = { remove = { "-flto=auto", "-ffat-lto-objects" } },
		ldflags = { remove = { "-flto=auto" } },
	},
	description = "Chromium Embedded Framework, a simple framework for embedding Chromium-based browsers in other applications",
	website = "https://chromiumembedded.github.io/cef/",
	git = "https://github.com/chromiumembedded/cef",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Marshall A. Greenblatt and the CEF and Chromium authors",
		website = "https://chromiumembedded.github.io/cef/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libcef.so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	ci = {
		-- Chromium: hours of compiling and several GB of memory per job, so
		-- the largest runner and more than the default 3 hours.
		tags = {
			["linux-amd64"] = "saas-linux-2xlarge-amd64",
			linux = "saas-linux-2xlarge-amd64",
		},
		timeout = "6h",
	},
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			files = { "/usr/lib/cef/libcef.so" },
			hints = { dnf = "cef", pacman = "cef" },
		},
		dev = {
			files = { "/usr/include/cef/include/cef_version.h" },
			hints = { dnf = "cef-devel", pacman = "cef" },
		},
	},
	tags = { "c++", "library", "web", "browser", "chromium" },
	sources = {
		{
			url = "https://commondatastorage.googleapis.com/chromium-browser-official/chromium-"
				.. chromium_version
				.. "-lite.tar.xz",
			sha512 = chromium_sha512,
		},
		{
			url = "https://github.com/chromiumembedded/cef/archive/" .. cef_commit .. ".tar.gz",
			name = "cef-" .. cef_commit .. ".tar.gz",
			sha512 = cef_sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/git",
					"zoi:@core/go",
					"zoi:@core/gperf",
					"zoi:@core/llvm",
					"zoi:@core/llvm:clang",
					"zoi:@core/llvm:clang-libs",
					"zoi:@core/llvm:compiler-rt",
					"zoi:@core/llvm:lld",
					"zoi:@core/ninja",
					"zoi:@core/nodejs",
					"zoi:@core/nodejs:npm",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/python/six",
					"zoi:@core/rsync",
					"zoi:@core/rust",
					"zoi:@core/rust-bindgen",
					"zoi:@main/jdk-openjdk:jre",
					"zoi:@main/python/pyparsing",
					"zoi:@core/brotli",
					-- the libraries libcef links (headers and .so links)
					"zoi:@core/alsa/lib:dev",
					"zoi:@core/brotli:dev",
					"zoi:@core/dav1d:dev",
					"zoi:@core/dbus",
					"zoi:@core/expat",
					"zoi:@core/flac:dev",
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					"zoi:@core/glib2:devel",
					"zoi:@core/harfbuzz",
					"zoi:@core/libdrm",
					"zoi:@core/libva",
					"zoi:@core/libffi",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libwebp:dev",
					"zoi:@core/libxkbcommon",
					"zoi:@core/libxml2",
					"zoi:@core/libxslt",
					"zoi:@core/nspr",
					"zoi:@core/nss",
					"zoi:@core/opus:dev",
					"zoi:@core/pulseaudio:dev",
					"zoi:@core/systemd:libs",
					"zoi:@core/wayland",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxcb:dev",
					"zoi:@core/xorg/libxcomposite:dev",
					"zoi:@core/xorg/libxdamage:dev",
					"zoi:@core/xorg/libxext:dev",
					"zoi:@core/xorg/libxfixes:dev",
					"zoi:@core/xorg/libxrandr:dev",
					"zoi:@core/xorg/libxtst:dev",
					"zoi:@core/zlib:minizip",
					"zoi:@core/zstd",
					"zoi:@main/at-spi2-core:dev",
					"zoi:@main/libglvnd",
					"zoi:@main/mesa",
					"zoi:@main/openh264:dev",
					"zoi:@main/pango:dev",
					"zoi:@main/pipewire:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/alsa/lib",
					"zoi:@core/brotli:libs",
					"zoi:@core/dav1d",
					"zoi:@core/dbus",
					"zoi:@core/expat",
					"zoi:@core/flac:libs",
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/harfbuzz",
					"zoi:@core/libdrm",
					"zoi:@core/libva",
					"zoi:@core/libffi",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libwebp",
					"zoi:@core/libxkbcommon",
					"zoi:@core/libxml2",
					"zoi:@core/libxslt",
					"zoi:@core/nspr",
					"zoi:@core/nss",
					"zoi:@core/opus",
					"zoi:@core/pulseaudio:libs",
					"zoi:@core/systemd:libs",
					"zoi:@core/xorg/libx11",
					"zoi:@core/xorg/libxcb",
					"zoi:@core/xorg/libxcomposite",
					"zoi:@core/xorg/libxdamage",
					"zoi:@core/xorg/libxext",
					"zoi:@core/xorg/libxfixes",
					"zoi:@core/xorg/libxrandr",
					"zoi:@core/zlib",
					"zoi:@core/zlib:minizip",
					"zoi:@core/zstd",
					"zoi:@main/at-spi2-core",
					"zoi:@main/mesa",
					"zoi:@main/openh264",
					"zoi:@main/pango",
					-- Chromium needs a font (Arch Linux's chromium: ttf-font)
					"zoi:@main/fonts/ttf-dejavu",
				},
				optional = {
					"zoi:@main/pipewire: WebRTC screen capture under Wayland",
				},
			},
			dev = {
				required = {
					"zoi:@main/cef",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/binutils",
			"zoi:@core/cmake",
			"zoi:@core/gcc",
			"zoi:@core/ninja",
		},
	},
})

local src = "chromium-" .. chromium_version
-- The libraries built against the system's copies (Arch Linux's
-- _system_libs keys; build/linux/unbundle/replace_gn_files.py names).
local system_libs = {
	"brotli",
	"dav1d",
	"flac",
	"fontconfig",
	"freetype",
	"harfbuzz",
	"libdrm",
	"libjpeg",
	"libwebp",
	"libxml",
	"libxslt",
	"openh264",
	"opus",
	"zlib",
	"zstd",
}

function prepare()
	once.run("prepared", function()
		sh.run(
			[=[
			cd "$SRC"
			# CEF into the Chromium tree.
			mv "../cef-$CEF_COMMIT" cef

			# The Chromium release CEF names (Arch Linux's check).
			expected="$(sed -n "s|.*refs/tags/\([0-9.]*\).*|\1|p" cef/CHROMIUM_BUILD_COMPATIBILITY.txt)"
			if [ "$expected" != "$CHROMIUM_VER" ]; then
				echo "CEF expects Chromium $expected, not $CHROMIUM_VER" >&2
				exit 1
			fi

			# Arch Linux: building against system libraries in official
			# builds; https://crbug.com/893950.
			sed -i 's/OFFICIAL_BUILD/GOOGLE_CHROME_BUILD/' \
				tools/generate_shim_headers/generate_shim_headers.py
			sed -i -e 's/\<xmlMalloc\>/malloc/' -e 's/\<xmlFree\>/free/' \
				-e '1i #include <cstdlib>' \
				third_party/blink/renderer/core/xml/*.cc \
				third_party/blink/renderer/core/xml/parser/xml_document_parser.cc \
				third_party/libxml/chromium/*.cc

			# Arch Linux's patches, in its order (each names its origin).
			for p in "$PKGLUADIR"/patches/*.patch; do
				patch -Np1 -i "$p"
			done

			# As Fedora: CEF's version and git helpers from files instead of
			# git history (an archive has none).
			cat >> cef/VERSION.in <<EOF
HASH=$CEF_COMMIT
MINOR=$CEF_MINOR
PATCH=$CEF_PATCH
EOF
			cat > cef/.git-version <<EOF
COMMIT_HASH=$CEF_COMMIT
URL=https://bitbucket.org/chromiumembedded/cef
EOF
			cat > .git-version <<EOF
COMMIT_HASH=refs/tags/$CHROMIUM_VER
URL=https://chromium.googlesource.com/chromium/src.git
EOF
			sed -i -e 's/\.get_cef_commit_components/.get_cef_version_components/g' \
				-e 's/\.get_cef_branch_version_components/.get_cef_version_components/g' \
				-e 's/if not on_release_branch/if False/g' \
				-e 's/%d/%s/g' \
				cef/tools/cef_version.py
			cat >> cef/tools/git_util.py <<'EOF'
import subprocess

def git_apply_patch_file(patch_path, patch_dir):
    try:
        subprocess.run(["patch", "-p0", "--ignore-whitespace",
                        "-N", "-i", patch_path], cwd=patch_dir, check=True)
    except subprocess.CalledProcessError:
        return "fail"
    return "apply"

def ver_info(path):
    info = {}
    for line in open(os.path.join(path, '.git-version')):
        key, val = line.strip().split("=")
        info[key] = val
    return info

def is_checkout(path):
    return os.path.exists(os.path.join(path, '.git-version'))

def get_hash(path='.', branch='HEAD'):
    return ver_info(path)["COMMIT_HASH"]

def get_url(path):
    return ver_info(path)["URL"]

def get_commit_number(path='.', branch='HEAD'):
    return 0
EOF

			# Arch Linux: CEF uses the system Clang.
			echo 'clang_exe = "clang"' >> cef/tools/clang_util.py

			# Arch Linux: the system tools where the build looks for its
			# prebuilt ones (for both architectures, as Arch Linux).
			mkdir -p \
				third_party/node/linux/node-linux-x64/bin \
				third_party/node/linux/node-linux-arm64/bin \
				third_party/jdk/current/bin \
				third_party/rust-toolchain/bin \
				third_party/dawn/tools/golang/linux-amd64/bin \
				third_party/dawn/tools/golang/linux-arm64/bin
			ln -s /usr/bin/node third_party/node/linux/node-linux-x64/bin/
			ln -s /usr/bin/node third_party/node/linux/node-linux-arm64/bin/
			ln -s /usr/bin/java third_party/jdk/current/bin/
			ln -s /usr/bin/rustc third_party/rust-toolchain/bin/
			ln -s /usr/bin/go third_party/dawn/tools/golang/linux-amd64/bin/
			ln -s /usr/bin/go third_party/dawn/tools/golang/linux-arm64/bin/
			rm -f third_party/gperf/cipd/bin/gperf
			ln -s /usr/bin/gperf third_party/gperf/cipd/bin/

			# Arch Linux: the bundled copies of the system libraries removed
			# (their GN files stay), then the GN files that use the system's.
			for lib in $SYSTEM_LIBS; do
				[ "$lib" = libjpeg ] && lib=libjpeg_turbo
				find "third_party/$lib" -type f \
					\! -path "third_party/$lib/chromium/*" \
					\! -path "third_party/$lib/google/*" \
					\! -path "third_party/harfbuzz-ng/utils/hb_scoped.h" \
					\! -regex '.*\.\(gn\|gni\|isolate\)' \
					-delete
			done
			./build/linux/unbundle/replace_gn_files.py --system-libraries $SYSTEM_LIBS
		]=],
			{
				SRC = src,
				CEF_COMMIT = cef_commit,
				CEF_MINOR = cef_minor,
				CEF_PATCH = cef_patch,
				CHROMIUM_VER = chromium_version,
				SYSTEM_LIBS = table.concat(system_libs, " "),
			}
		)
	end)
end

function build()
	once.run("built", function()
		sh.run(
			[=[
			cd "$SRC"
			case "$ARCH" in
				amd64) cpu=x64 ;;
				arm64) cpu=arm64 ;;
				*) echo "unsupported architecture $ARCH" >&2; exit 1 ;;
			esac
			out="out/Release_GN_$cpu"

			export CC=clang CXX=clang++ AR=ar NM=nm

			# GN from the tarball's copy, first on PATH; depot_tools (CEF's
			# gclient_hook.py needs it) last, without its ninja wrapper.
			python3 tools/gn/bootstrap/bootstrap.py --skip-generate-buildfiles \
				--build-path=out/gn-bootstrap -j"$(nproc)"
			mkdir -p "$PWD/zoi-bin"
			ln -sf "$PWD/out/gn-bootstrap/gn" "$PWD/zoi-bin/gn"
			rm -f third_party/depot_tools/ninja
			export PATH="$PWD/zoi-bin:$PATH:$PWD/third_party/depot_tools"

			# Arch Linux's GN arguments.
			clang_version="$(clang --version | sed -n 's/.*clang version \([0-9]\+\).*/\1/p' | head -n 1)"
			rustc_version="$(rustc --version | awk '{ print $2 }')"
			flags='custom_toolchain="//build/toolchain/linux/unbundle:default"'
			flags="$flags host_toolchain=\"//build/toolchain/linux/unbundle:default\""
			flags="$flags is_official_build=true symbol_level=0"
			flags="$flags treat_warnings_as_errors=false fatal_linker_warnings=false"
			flags="$flags disable_fieldtrial_testing_config=true"
			flags="$flags blink_enable_generated_code_formatting=false"
			flags="$flags ffmpeg_branding=\"Chrome\" proprietary_codecs=true"
			flags="$flags rtc_use_pipewire=true link_pulseaudio=true"
			flags="$flags use_custom_libcxx=true use_sysroot=false use_system_libffi=true"
			flags="$flags use_qt5=false use_qt6=false use_gtk=false use_cups=false"
			flags="$flags use_gio=false use_kerberos=false use_libpci=false use_udev=true"
			flags="$flags cef_use_gtk=false enable_remoting=false use_vaapi=true"
			flags="$flags use_clang_modules=false devtools_bundle=false"
			flags="$flags clang_base_path=\"/usr\" clang_use_chrome_plugins=false"
			flags="$flags clang_version=\"$clang_version\" chrome_pgo_phase=0"
			flags="$flags rust_sysroot_absolute=\"/usr\" rust_bindgen_root=\"/usr\""
			flags="$flags rustc_version=\"$rustc_version\""
			if [ "$cpu" = arm64 ]; then
				flags="$flags target_cpu=\"arm64\""
			fi
			export GN_DEFINES="$flags"
			export GN_OUT_CONFIGS="Release_GN_$cpu"
			# Nightly Rust features with the stable compiler, as Arch Linux.
			export RUSTC_BOOTSTRAP=1

			# Arch Linux's compiler flags: deterministic builds, no unknown
			# warning noise, Chromium's own symbol level, and the flags that
			# break its build or ThinLTO dropped.
			CFLAGS="${CFLAGS:-} -Wno-builtin-macro-redefined -Wno-unknown-warning-option"
			CXXFLAGS="${CXXFLAGS:-} -Wno-builtin-macro-redefined -Wno-unknown-warning-option"
			CPPFLAGS="${CPPFLAGS:-} -D__DATE__=  -D__TIME__=  -D__TIMESTAMP__="
			for f in '-g ' -fexceptions -fcf-protection -fstack-clash-protection; do
				CFLAGS="${CFLAGS/$f/}"
				CXXFLAGS="${CXXFLAGS/$f/}"
			done
			CXXFLAGS="${CXXFLAGS/-Wp,-D_GLIBCXX_ASSERTIONS/}"
			if [ "$cpu" = arm64 ]; then
				CFLAGS="$(printf '%s' "$CFLAGS" | sed 's/-march=[^ ]*//')"
				CXXFLAGS="$(printf '%s' "$CXXFLAGS" | sed 's/-march=[^ ]*//')"
			fi
			export CFLAGS CXXFLAGS CPPFLAGS

			python3 cef/tools/gclient_hook.py
			sed -i '/__sanitizer_set_death_callback/d' v8/src/sandbox/testing.cc

			# Tens of thousands of lines, too many for CI's log: they go to
			# a file. Every five minutes the log gets the last step ("[done/
			# all seconds]"); after a failure the failed steps with their
			# output, and the errors alone in case warnings fill that.
			log="$PWD/ninja.log"
			NINJA_STATUS='[%f/%t %es] ' ninja -C "$out" libcef chrome_sandbox \
				> "$log" 2>&1 &
			ninja_pid=$!
			progress() {
				tail -n 2000 "$log" | grep '^\[[0-9]' | tail -n 1 | cut -c1-200
			}
			seconds=0
			while kill -0 "$ninja_pid" 2>/dev/null; do
				sleep 5
				seconds=$((seconds + 5))
				[ $((seconds % 300)) -ne 0 ] || progress
			done
			failed=0
			wait "$ninja_pid" || failed=$?
			progress
			if [ "$failed" -ne 0 ]; then
				echo "ninja failed ($failed):"
				if grep -q '^FAILED:' "$log"; then
					sed -n '/^FAILED:/,$p' "$log" | cut -c1-2000 | head -n 400
					echo "Errors:"
					grep -E '(^|[ :])(fatal )?error(\[E[0-9]+\])?:' "$log" |
						cut -c1-500 | head -n 60 || true
				else
					tail -n 100 "$log" | cut -c1-2000
				fi
				exit 1
			fi

			# CEF's minimal binary distribution (../distrib_minimal).
			python3 cef/tools/make_distrib.py \
				--distrib-subdir=distrib \
				--output-dir=.. \
				--ninja-build \
				"--$cpu-build" \
				--minimal \
				--no-docs \
				--no-archive
		]=],
			{ SRC = src, ARCH = SYSTEM.ARCH }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	if sub == "main" then
		-- Arch Linux's layout: the runtime and resources in /usr/lib/cef,
		-- chrome-sandbox setuid root (the sandbox helper for systems
		-- without unprivileged user namespaces).
		sh.run([[
			cd distrib_minimal
			install -d "$ROOT/usr/lib/cef"
			cp -r Release/* "$ROOT/usr/lib/cef/"
			cp -r Resources/* "$ROOT/usr/lib/cef/"
			install -m4755 Release/chrome-sandbox "$ROOT/usr/lib/cef/chrome-sandbox"
		]])
	elseif sub == "dev" then
		-- The headers, the libcef_dll wrapper sources (without its include
		-- targets: the headers are elsewhere) and Arch Linux's FindCEF.cmake
		-- (Fedora's, with Arch Linux's paths), which builds the wrapper.
		sh.run([[
			cd distrib_minimal
			install -d "$ROOT/usr/include/cef" "$ROOT/usr/src/cef"
			cp -a include "$ROOT/usr/include/cef/"
			cp -a libcef_dll "$ROOT/usr/src/cef/"
			sed -i -e '/\.\.\/include/d' "$ROOT/usr/src/cef/libcef_dll/CMakeLists.txt"
			install -Dm644 "$PKGLUADIR/files/FindCEF.cmake" -t "$ROOT/usr/share/cmake/Modules/"
		]])
	end

	zlicense("distrib_minimal/LICENSE.txt", "LICENSE-CEF")
	zlicense(src .. "/LICENSE", "LICENSE-CHROMIUM")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The distribution carries this CEF version (from VERSION.in and the
		-- .git-version files), the staged libcef links the system libraries
		-- chosen above, the sandbox helper is setuid, and the ICU data and
		-- resources are in place.
		main = [=[
			lib="$ROOT/usr/lib/cef"
			grep -q "CEF_VERSION \"$VER+g$SHORT+chromium-$CHROMIUM_VER\"" distrib_minimal/include/cef_version.h
			needed=$(readelf -d "$lib/libcef.so" | sed -n 's/.*Shared library: \[\(.*\)\]/\1/p')
			for so in libnss3 libdrm libfontconfig libfreetype libharfbuzz libjpeg libwebp libxml2 libopus libdav1d libzstd libminizip libbrotlidec libopenh264 libpulse; do
				printf '%s\n' "$needed" | grep -q "^$so\.so" || { echo "missing $so"; exit 1; }
			done
			test -u "$lib/chrome-sandbox"
			test -f "$lib/icudtl.dat"
			test -f "$lib/resources.pak"
			test -f "$lib/v8_context_snapshot.bin"
			test -d "$lib/locales"
		]=],
		-- A client using CefInitialize is compiled and linked against the
		-- staged library and the libcef_dll wrapper, which FindCEF.cmake
		-- builds from the staged sources.
		dev = [=[
			test -f "$ROOT/usr/include/cef/include/cef_api_versions.h"
			grep -q 'CEF_API_VERSION_LAST' "$ROOT/usr/include/cef/include/cef_api_versions.h"
			w="$(mktemp -d "$PWD/cef-test.XXXXXX")"
			mkdir -p "$w/cmake"
			sed -e "s|/usr/include/cef|$ROOT/usr/include/cef|" \
				-e "s|/usr/lib/cef|$PWD/distrib_minimal/Release|" \
				-e "s|/usr/src/cef|$ROOT/usr/src/cef|" \
				"$ROOT/usr/share/cmake/Modules/FindCEF.cmake" > "$w/cmake/FindCEF.cmake"
			cat > "$w/CMakeLists.txt" <<'EOF'
cmake_minimum_required(VERSION 3.21)
project(cef_test CXX)
list(APPEND CMAKE_MODULE_PATH "${CMAKE_SOURCE_DIR}/cmake")
find_package(CEF REQUIRED)
add_executable(t t.cc)
target_compile_features(t PRIVATE cxx_std_20)
target_link_libraries(t PRIVATE CEF::Wrapper CEF::Library)
EOF
			cat > "$w/t.cc" <<'EOF'
#include "include/cef_app.h"
#include "include/cef_version.h"
#include <cstdio>
int main(int argc, char **argv) {
	CefMainArgs args(argc, argv);
	std::printf("%s\n", CEF_VERSION);
	return argc > 1 ? CefExecuteProcess(args, nullptr, nullptr) : 0;
}
EOF
			cmake -S "$w" -B "$w/build" -G Ninja -DCMAKE_BUILD_TYPE=Release
			cmake --build "$w/build"
			LD_LIBRARY_PATH="$PWD/distrib_minimal/Release" "$w/build/t" | grep -q "^$VER+"
			rm -rf "$w"
		]=],
	}
	if checks[sub] then
		sh.run(checks[sub], {
			VER = version,
			SHORT = cef_commit:sub(1, 7),
			CHROMIUM_VER = chromium_version,
		})
	end
	return true
end
