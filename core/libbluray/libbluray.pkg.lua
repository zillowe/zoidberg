local version = ZOI.VERSION or "1.5.0"
local meson = REQUIRE("meson")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- VideoLAN's release tarball, pinned by the hash in Alpine Linux's APKBUILD
-- (sha512; the sha256 VideoLAN publishes next to it and Homebrew's
-- match). Arch Linux builds 1.5.1 from git, for which no tarball hash is
-- published. The release's signature (.asc) is a DSA key's SHA-1
-- signature, which Zoi's verifier refuses, so the hash is the trust
-- anchor.
local sha512 =
	"f35d89097ad0c263ffa2102aba0068e7fe9b85afe27b14cf3c34ed6eff5876d1528aa8a62c3941b767353be2e1de4ae765f1402bd44af4544d922ffb69cea354"

-- As Arch Linux: Meson, with fontconfig, FreeType (text subtitles and
-- BD-J fonts) and libxml2 (disc metadata), the tools (bd_info,
-- bd_list_titles, bd_splice) and the BD-J JARs (Blu-ray menus written in
-- Java), built with @main/jdk-openjdk's javac and @main/ant and installed
-- in /usr/share/java; libbluray runs them in a JVM it loads at run time
-- (optional: @main/jdk-openjdk's runtime, with its desktop parts for the
-- menus' AWT). Unlike Arch Linux:
--   - libudfread is core/libudfread, not built in from a git submodule;
--   - the JVM's home is compiled in as /usr/lib/jvm/default-runtime
--     (-Djdk_home, which @main/jdk-openjdk links to its runtime):
--     libbluray's own list of JVM directories does not include it, and
--     Zoidberg has no /usr/lib/jvm/default-java. JAVA_HOME still
--     overrides it;
--   - libaacs and libbdplus, which libbluray loads at run time when
--     present, are not packaged: they circumvent the discs' copy
--     protection (AACS, BD+). Unencrypted discs and images play.
-- core/ffmpeg links it (--enable-libbluray).

metadata({
	name = "libbluray",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Library to access Blu-ray discs for video playback",
	website = "https://www.videolan.org/developers/libbluray.html",
	git = "https://code.videolan.org/videolan/libbluray.git",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "VideoLAN and the libbluray authors",
		website = "https://www.videolan.org/developers/libbluray.html",
	},
	-- main: libbluray.so.4, the tools and the BD-J JARs
	-- dev: the headers, libbluray.so and the pkg-config file
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "bd_info", "bd_list_titles", "bd_splice" },
		dev = {},
	},
	sub_provides = {
		main = { "libbluray.so" },
		dev = {},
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
			libs = { "libbluray.so.4" },
			hints = { dnf = "libbluray", pacman = "libbluray" },
		},
	},
	tags = { "c", "library", "video", "bluray" },
	sources = {
		{
			url = "https://download.videolan.org/pub/videolan/libbluray/"
				.. version
				.. "/libbluray-"
				.. version
				.. ".tar.xz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					"zoi:@core/gcc",
					"zoi:@core/libudfread:dev",
					"zoi:@core/libxml2",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					-- test() lists the BD-J JAR.
					"zoi:@core/unzip",
					-- The BD-J JARs (javac, and the JNI headers of
					-- -Djdk_home).
					"zoi:@main/ant",
					"zoi:@main/jdk-openjdk",
					"zoi:@main/jdk-openjdk:jdk",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					"zoi:@core/glibc",
					"zoi:@core/libudfread",
					"zoi:@core/libxml2",
				},
				optional = {
					"zoi:@main/jdk-openjdk:jre: Blu-ray Java (BD-J) menus",
				},
			},
			dev = {
				required = {
					"zoi:@core/libbluray",
					"zoi:@core/libudfread:dev",
				},
			},
		},
	},
})

local src = "libbluray-" .. version
local build_dir = "build"

function build()
	once.run("built", function()
		meson.setup(src, build_dir, {
			"-Ddefault_library=shared",
			"-Dbdj_jar=enabled",
			"-Djdk_home=/usr/lib/jvm/default-runtime",
			"-Dfontconfig=enabled",
			"-Dfreetype=enabled",
			"-Dlibxml2=enabled",
			"-Denable_tools=true",
		})
		meson.compile(build_dir)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, then each sub-package keeps its files.
	meson.install(build_dir)
	if sub == "main" then
		files.keep({ "usr/lib/libbluray.so.*", "usr/bin", "usr/share/java" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/libbluray.so", "usr/lib/pkgconfig" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The libraries are linked (libudfread from core, not built in),
		-- and bd_info fails cleanly on a directory that is not a disc.
		main = [[
			lib="$(ls "$ROOT"/usr/lib/libbluray.so.*.*)"
			for dep in libudfread libxml2 libfreetype libfontconfig; do
				readelf -d "$lib" | grep -q "NEEDED.*\[$dep\.so" \
					|| { echo "not linked: $dep" >&2; exit 1; }
			done
			readelf -Ws --dyn-syms "$lib" | grep -q ' bd_open$'
			# The BD-J JARs, with libbluray's Java classes, and the JVM home
			# compiled in.
			for jar in libbluray-j2se-$VER.jar libbluray-awt-j2se-$VER.jar; do
				test -s "$ROOT/usr/share/java/$jar"
			done
			unzip -l "$ROOT/usr/share/java/libbluray-j2se-$VER.jar" | grep -q 'org/videolan/Libbluray.class'
			strings "$lib" | grep -qx '/usr/lib/jvm/default-runtime'
			w="$(mktemp -d "$PWD/libbluray-test.XXXXXX")"
			if LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/bd_info" "$w" >"$w/out" 2>&1; then
				echo "bd_info accepted an empty directory" >&2
				exit 1
			fi
			rm -rf "$w"
		]],
		dev = [[
			test -f "$ROOT/usr/include/libbluray/bluray.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libbluray)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
