local version = ZOI.VERSION or "1.2.3"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (freedesktop.org); the hash matches Alpine
-- Linux's APKBUILD and Fedora's sources file (sha512), and the tarball is
-- checked against its signature with the key Arch Linux lists for the git
-- tag it builds.
local sha512 =
	"8c2ac4ec88cc2b998f73975f910237ad1c2c59c41809e0c09d4a5c91be250343ac982850c4220a6e444b79d1499ac815b8d9fbb7c85852a2c44d87c1744f8d96"
-- Matthias Klumpp, who signs AppStream releases (listed by Arch Linux).
local signing_keys = { "D33A3F0CA16B0ACC51A60738494C8A5FBF4DECEB" }

-- The AppStream metadata library and appstreamcli (software centres,
-- Flatpak, the desktops' application metadata), as Arch Linux builds it:
-- stemming (@main/snowball's libstemmer), libsystemd, zstd, Wayland display
-- detection, the introspection data and Vala bindings, the compose library
-- and tool (appstream-compose, rendering icons, fonts and screenshots with
-- libvips, Cairo and Pango, hashing with BLAKE3), the Qt 6 library, the
-- manual pages and bash completion, the API reference (gi-docgen), and
-- Arch Linux's pacman hook as a Zoi hook (hooks/): the system catalog
-- cache is refreshed when catalog metadata changes. Split (Arch's package
-- names in brackets):
--   main:    appstreamcli, libappstream and its typelib, the catalog and
--            metainfo data [appstream]
--   dev:     libappstream's headers, .so link, pkg-config file, GIR and
--            Vala bindings
--   compose: appstreamcli-compose, libappstream-compose with its headers,
--            GIR and typelib, and the media worker, so that the main
--            library does not pull in libvips (Arch Linux keeps them in
--            appstream; Debian splits them the same way)
--   qt:      libAppStreamQt with its headers and CMake package
--            [appstream-qt]
--   docs:    the API reference and specification
-- Upstream's tests are not run, as in Arch Linux; test() validates and
-- reads metadata with the staged tools.

metadata({
	name = "appstream",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Provides a standard for creating app stores across distributions",
	website = "https://www.freedesktop.org/wiki/Distributions/AppStream/",
	git = "https://github.com/ximion/appstream",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Matthias Klumpp and the AppStream contributors",
		website = "https://www.freedesktop.org/wiki/Distributions/AppStream/",
	},
	sub_packages = { "main", "dev", "compose", "qt", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "appstreamcli" },
		dev = {},
		compose = {},
		qt = {},
		docs = {},
	},
	sub_provides = {
		main = { "libappstream.so" },
		dev = {},
		compose = { "libappstream-compose.so" },
		qt = { "libAppStreamQt.so" },
		docs = {},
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
			libs = { "libappstream.so.5" },
			commands = { "appstreamcli" },
			hints = { dnf = "appstream", pacman = "appstream", apt = "appstream" },
		},
		compose = {
			libs = { "libappstream-compose.so.1" },
			hints = { dnf = "appstream-compose", pacman = "appstream", apt = "appstream-compose" },
		},
		qt = {
			libs = { "libAppStreamQt.so.3" },
			hints = { dnf = "appstream-qt", pacman = "appstream-qt", apt = "libappstreamqt3" },
		},
	},
	tags = { "c", "library", "metadata", "software-center", "desktop" },
	sources = {
		{
			url = "https://www.freedesktop.org/software/appstream/releases/AppStream-" .. version .. ".tar.xz",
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
					"zoi:@core/bash-completion",
					"zoi:@core/curl",
					-- The manual pages (xsltproc and the DocBook stylesheets).
					"zoi:@core/docbook/xml",
					"zoi:@core/docbook/xsl",
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/gi-docgen",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/gperf",
					"zoi:@core/itstool",
					"zoi:@core/libxml2",
					"zoi:@core/libxslt",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/systemd",
					"zoi:@core/vala",
					"zoi:@core/wayland",
					"zoi:@core/zstd",
					"zoi:@main/cairo:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/libblake3:dev",
					"zoi:@main/libfyaml:dev",
					"zoi:@main/libvips:dev",
					"zoi:@main/libxmlb:dev",
					"zoi:@main/pango:dev",
					"zoi:@main/snowball:dev",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@main/libvips:jxl",
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libxml2",
					"zoi:@core/systemd:libs",
					"zoi:@core/zstd",
					"zoi:@main/libfyaml",
					"zoi:@main/libxmlb",
					"zoi:@main/snowball:libstemmer",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/appstream",
				},
			},
			compose = {
				required = {
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@main/appstream",
					"zoi:@main/cairo",
					"zoi:@main/libblake3",
					"zoi:@main/libfyaml",
					"zoi:@main/libvips",
					-- The media worker does not start without JPEG XL.
					"zoi:@main/libvips:jxl",
					"zoi:@main/pango",
				},
			},
			qt = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@main/appstream",
					"zoi:@main/kde/qt6/base",
				},
			},
			docs = {},
		},
	},
})

local src = "AppStream-" .. version
local compose_files = {
	"usr/include/appstream-compose",
	"usr/lib/appstreamcli-compose",
	"usr/lib/ascompose",
	"usr/lib/libappstream-compose.*",
	"usr/lib/pkgconfig/appstream-compose.pc",
	"usr/lib/girepository-1.0/AppStreamCompose-1.0.typelib",
	"usr/share/gir-1.0/AppStreamCompose-1.0.gir",
	"usr/share/man/man1/appstreamcli-compose.1*",
}
local qt_files = {
	"usr/include/AppStreamQt",
	"usr/lib/cmake/AppStreamQt",
	"usr/lib/libAppStreamQt.*",
}
local dev_files = {
	"usr/include/appstream",
	"usr/lib/libappstream.so",
	"usr/lib/pkgconfig/appstream.pc",
	"usr/share/gir-1.0/AppStream-1.0.gir",
	"usr/share/vala",
}
local docs_files = { "usr/share/doc" }

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dqt=true",
			"-Dvapi=true",
			"-Dcompose=true",
			"-Dstemming=true",
			"-Dsystemd=true",
			"-Dgir=true",
			"-Dzstd-support=true",
			"-Dblake3-support=true",
			"-Ddisplay-detection=wayland",
			"-Dapidocs=true",
			"-Dman=true",
			"-Dbash-completion=true",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.remove(compose_files)
		files.remove(qt_files)
		files.remove(dev_files)
		files.remove(docs_files)
		zcp("${pkgluadir}/hooks/update-appstream-cache.hook.yaml", "${pkgstore}/hooks/update-appstream-cache.hook.yaml")
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "compose" then
		files.keep(compose_files)
	elseif sub == "qt" then
		files.keep(qt_files)
	elseif sub == "docs" then
		files.keep(docs_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- A metainfo file validated and its component read back with the
		-- staged appstreamcli.
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			cli="$ROOT/usr/bin/appstreamcli"
			"$cli" --version | grep -F "$VER"
			cat > org.zoi.Test.metainfo.xml <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<component type="console-application">
  <id>org.zoi.Test</id>
  <metadata_license>CC0-1.0</metadata_license>
  <project_license>MIT</project_license>
  <name>Zoi Test</name>
  <summary>A component used to test AppStream</summary>
  <description><p>Checks that appstreamcli reads metainfo files.</p></description>
  <developer id="org.zoi"><name>Zoi</name></developer>
  <url type="homepage">https://example.org/</url>
  <provides><binary>zoi-test</binary></provides>
  <releases><release version="1.0" date="2026-01-01"/></releases>
</component>
EOF
			"$cli" validate --no-net --pedantic --explain org.zoi.Test.metainfo.xml || \
				"$cli" validate --no-net org.zoi.Test.metainfo.xml
			"$cli" convert --format=yaml org.zoi.Test.metainfo.xml - | grep -q 'ID: org.zoi.Test'
			test -s "$ROOT/usr/lib/girepository-1.0/AppStream-1.0.typelib"
			readelf -d "$ROOT/usr/lib/libappstream.so.5" | grep -q 'libstemmer'
			test -f "$ROOT/usr/share/bash-completion/completions/appstreamcli"
			ls "$ROOT"/usr/share/man/man1/appstreamcli.1* >/dev/null
		]],
		dev = [[
			test -f "$ROOT/usr/include/appstream/appstream.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion appstream)" = "$VER"
			test -s "$ROOT/usr/share/gir-1.0/AppStream-1.0.gir"
			test -s "$ROOT/usr/share/vala/vapi/appstream.vapi"
		]],
		compose = [[
			test -x "$ROOT/usr/lib/appstreamcli-compose"
			test -x "$ROOT/usr/lib/ascompose/asc-mediaworker"
			readelf -d "$ROOT/usr/lib/ascompose/asc-mediaworker" | grep -q 'libvips'
			# It starts (libvips has what it wants) and misses only its parent.
			LD_LIBRARY_PATH="$ROOT/usr/lib:$PWD/build/src" "$ROOT/usr/lib/ascompose/asc-mediaworker" > worker.txt 2>&1 || true
			cat worker.txt
			grep -F 'not useful on its own' worker.txt
			readelf -d "$ROOT/usr/lib/libappstream-compose.so.1" | grep -q 'libblake3'
			test -s "$ROOT/usr/lib/girepository-1.0/AppStreamCompose-1.0.typelib"
			test -f "$ROOT/usr/include/appstream-compose/appstream-compose.h"
		]],
		qt = [[
			test -e "$ROOT/usr/lib/libAppStreamQt.so.3"
			readelf -d "$ROOT/usr/lib/libAppStreamQt.so.3" | grep -q 'libQt6Core'
			test -f "$ROOT/usr/include/AppStreamQt/pool.h"
			test -f "$ROOT/usr/lib/cmake/AppStreamQt/AppStreamQtConfig.cmake"
		]],
		docs = [[find "$ROOT/usr/share/doc" -name index.html | grep -q .]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
