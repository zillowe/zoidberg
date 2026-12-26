local version = ZOI.VERSION or "0.16.0"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The release tarball; the hash matches Alpine Linux's APKBUILD and
-- Fedora's sources file (sha512), and Arch Linux's sha256. The release is
-- also checked against its signature, made with the key Arch Linux lists
-- (Victor Toso; the committed key is keyserver.ubuntu.com's copy, as
-- keys.openpgp.org's has no user IDs).
local sha512 =
	"21fb8cc3cc4b3c185a1d3735dfda5df054e9244eeec9f3e2e2cf6f67acce70b213766502e55ac7c7e3b69872895cb28b79a39b4d428b63e030eaa157b6c48731"
local signing_keys = {
	"206D3B352F566F3B0E6572E997D9123DE37A484F",
}

-- The SPICE server library (libspice-server), the remote display, audio,
-- USB and smartcard channels QEMU's spice displays serve, as Arch Linux
-- builds it: Opus audio, LZ4 compression, SASL authentication and
-- smartcards (libcacard), without the GStreamer video encoders (Arch's
-- -D gstreamer=no). Arch's two patches, Fedora's (patches/): a C++
-- designated-initializer fix in the tests, and the fix for keyboard and
-- mouse state leaked on interface removal (a crash at VM shutdown).
-- The HTML manual and design documents are built with asciidoc
-- (@core/asciidoc; Arch Linux's build has none, so it ships none); meson
-- builds but does not install them, so package() does.
--   main: libspice-server.so.1
--   dev:  its headers, .so link and pkg-config file
--   docs: the manual (single page and chunked) and the design documents

metadata({
	name = "spice",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "SPICE server",
	website = "https://www.spice-space.org",
	git = "https://gitlab.freedesktop.org/spice/spice",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The SPICE project",
		website = "https://www.spice-space.org",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libspice-server.so" },
		dev = {},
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
			libs = { "libspice-server.so.1" },
			hints = { dnf = "spice-server", pacman = "spice", apt = "libspice-server1" },
		},
	},
	tags = { "c", "library", "remote-desktop", "virtualization", "spice" },
	sources = {
		{
			url = "https://www.spice-space.org/download/releases/spice-server/spice-" .. version .. ".tar.bz2",
			sha512 = sha512,
			sig = ".sig",
			keys = signing_keys,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cyrus-sasl:libs",
					"zoi:@core/gcc",
					"zoi:@core/glib2:devel",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/lz4",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/openssl",
					"zoi:@core/opus:dev",
					"zoi:@core/patch",
					"zoi:@core/pixman:dev",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/zlib",
					"zoi:@main/libcacard:dev",
					-- spice-common's protocol code generator
					"zoi:@main/python/pyparsing",
					"zoi:@main/spice-protocol",
					-- upstream's tests (Arch Linux's checkdepends)
					"zoi:@main/gdk-pixbuf2:dev",
					"zoi:@main/glib-networking",
					-- the HTML manual (a2x validates against the DTD)
					"zoi:@core/asciidoc",
					"zoi:@core/docbook-xml",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/cyrus-sasl:libs",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/lz4",
					"zoi:@core/openssl",
					"zoi:@core/opus",
					"zoi:@core/pixman",
					"zoi:@core/zlib",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@core/opus:dev",
					"zoi:@core/pixman:dev",
					"zoi:@main/libcacard:dev",
					"zoi:@main/spice",
					"zoi:@main/spice-protocol",
				},
			},
			docs = {},
		},
	},
})

local src = "spice-" .. version
local lib_files = { "usr/lib/libspice-server.so.*" }

function prepare()
	once.run("prepared", function()
		-- As Arch Linux: the library version comes from the release's
		-- three-part version (not from git), meson dist is dropped, and the
		-- two patches.
		sh.run(
			[[
			cd "$SRC"
			sed -i "s/if not version_info.contains('git')/if version_info.length() >= 4/" server/meson.build
			sed -i "/meson-dist/d" meson.build
			patch -Np1 -i "$PKGLUADIR/patches/0001-test-display-base-Fix-C-designated-initializer-for-a.patch"
			patch -Np1 -i "$PKGLUADIR/patches/0001-inputs-Fix-keyboard-and-mouse-state-leaks-on-interfa.patch"
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		-- Arch Linux's options, with the HTML manual (asciidoc).
		meson.setup(src, "build", {
			"-Dgstreamer=no",
			"-Dlz4=true",
			"-Dsasl=true",
			"-Dopus=enabled",
			"-Dsmartcard=enabled",
			"-Dmanual=true",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.keep(lib_files)
	elseif sub == "dev" then
		files.remove(lib_files)
	elseif sub == "docs" then
		sh.run([[
			d="$ROOT/usr/share/doc/spice"
			install -Dm644 build/docs/manual/manual.html -t "$d/"
			install -m644 build/docs/*.html "$d/"
			cp -r build/docs/manual/manual.chunked "$d/"
		]])
		files.keep({ "usr/share/doc/spice" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "main" then
		-- Upstream's tests, as Arch Linux runs them; then the staged
		-- library links the optional features it was built with.
		meson.test("build")
		sh.run([[
			lib="$ROOT/usr/lib/libspice-server.so.1"
			test -e "$lib"
			# (Of libcacard only the protocol headers are used.)
			for dep in libopus liblz4 libsasl2 libjpeg libssl; do
				readelf -d "$lib" | grep "NEEDED.*$dep"
			done
			nm -D --defined-only "$lib" | grep -qw spice_server_new
		]])
	elseif sub == "dev" then
		sh.run(
			[[
			test -f "$ROOT/usr/include/spice-server/spice.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion spice-server)" = "$VER"
		]],
			{ VER = version }
		)
	elseif sub == "docs" then
		sh.run([[
			grep -q '<html' "$ROOT/usr/share/doc/spice/manual.html"
			test -f "$ROOT/usr/share/doc/spice/spice_protocol.html"
			test -f "$ROOT/usr/share/doc/spice/manual.chunked/index.html"
		]])
	end
	return true
end
