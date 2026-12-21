local version = ZOI.VERSION or "0.9.15"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag; the hash matches Fedora's sources
-- file (sha512). Upstream does not sign releases (Arch Linux builds the
-- unsigned git tag).
local sha512 = "3ad7e14eef3b591574714e320257ac465778e05bd157ddff09e48b990f35890bfa6883ce4ac027fcb08dccd96f721117d56aaee681482f7643cfee9adc59804b"

-- The LibVNCServer and LibVNCClient libraries, as Arch Linux builds them
-- (its dependency set: GnuTLS with libgcrypt for TLS and the VNC/Apple
-- authentication ciphers, libjpeg-turbo and libpng for Tight encoding, LZO,
-- zlib, Cyrus SASL, WebSockets and systemd socket activation),
-- gnome-remote-desktop's VNC backend uses LibVNCServer. The example
-- programs are not built (-DWITH_EXAMPLES=OFF; they are not installed in
-- Arch either), and OpenSSL is not used for crypto (-DWITH_OPENSSL=OFF, as
-- Arch's GnuTLS/libgcrypt dependencies). Upstream's tests run in test() as
-- Arch Linux runs them.
--   main: the libraries
--   dev:  headers, .so links, CMake and pkg-config files

metadata({
	name = "libvncserver",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Cross-platform C libraries that allow you to easily implement VNC server or client functionality",
	website = "https://libvnc.github.io/",
	git = "https://github.com/LibVNC/libvncserver",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Johannes Schindelin, Christian Beier and the LibVNC contributors",
		website = "https://libvnc.github.io/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libvncserver.so", "libvncclient.so" },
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
			libs = { "libvncserver.so.1", "libvncclient.so.1" },
			hints = { dnf = "libvncserver", pacman = "libvncserver", apt = "libvncserver1" },
		},
	},
	tags = { "c", "library", "vnc", "remote-desktop" },
	sources = {
		{
			url = "https://github.com/LibVNC/libvncserver/archive/LibVNCServer-"
				.. version
				.. "/LibVNCServer-"
				.. version
				.. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cmake",
					"zoi:@core/cyrus-sasl",
					"zoi:@core/gcc",
					"zoi:@core/gnutls",
					"zoi:@core/libgcrypt",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libpng",
					"zoi:@core/lzo",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/systemd",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/cyrus-sasl:libs",
					"zoi:@core/glibc",
					"zoi:@core/gnutls",
					"zoi:@core/libgcrypt",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libpng",
					"zoi:@core/lzo",
					"zoi:@core/systemd:libs",
					"zoi:@core/zlib",
				},
			},
			dev = {
				required = {
					"zoi:@main/libvncserver",
				},
			},
		},
	},
})

local src = "libvncserver-LibVNCServer-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libvncserver.so",
	"usr/lib/libvncclient.so",
	"usr/lib/cmake",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DCMAKE_POLICY_VERSION_MINIMUM=3.5",
			"-DWITH_OPENSSL=OFF",
			"-DWITH_GNUTLS=ON",
			"-DWITH_GCRYPT=ON",
			"-DWITH_SASL=ON",
			"-DWITH_SYSTEMD=ON",
			"-DWITH_EXAMPLES=OFF",
			"-DWITH_FFMPEG=OFF",
			"-DWITH_GTK=OFF",
			"-DWITH_QT=OFF",
			"-DWITH_SDL=OFF",
			"-DWITH_LIBSSHTUNNEL=OFF",
			"-DWITH_TESTS=ON",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		files.remove(dev_files)
	else
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests, as Arch Linux runs them, then the staged
		-- libraries and their TLS backend.
		main = [[
			ctest --test-dir build --output-on-failure
			test -e "$ROOT/usr/lib/libvncserver.so.1"
			test -e "$ROOT/usr/lib/libvncclient.so.1"
			readelf -d "$ROOT/usr/lib/libvncserver.so.1" | grep -q 'libgnutls'
			readelf -d "$ROOT/usr/lib/libvncserver.so.1" | grep -q 'libsystemd'
		]],
		dev = [[
			test -f "$ROOT/usr/include/rfb/rfb.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libvncserver)" = "$VER"
		]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
