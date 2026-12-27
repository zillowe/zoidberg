local version = ZOI.VERSION or "2.5.33"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (SourceForge); the hash matches Alpine Linux's
-- APKBUILD and Fedora's sources file (sha512), published for 2.5.33 (Arch
-- Linux builds the 2.5.34 git tag), and the tarball is checked against its
-- signature with the key Arch Linux lists.
local sha512 =
	"5a987fb712c704bbb276d4ff5319d96b9096a6e4be303d38f97e0eafc01b47def93ab4b6d3acb76cb7597edd846d2dac4b0227a3e8d2ec8634f5e52de69a6da4"
-- Marcus Meißner, who signs the releases (listed by Arch Linux).
local signing_keys = { "7C4AFD61D8AAE7570796A5172209D6902F969C95" }

-- Digital camera access (gvfs-gphoto2, KDE's kio-extras, SANE's gphoto2
-- backend), with the camera drivers and port drivers Arch Linux builds (EXIF
-- through libexif, JPEG, TIFF, GD, libcurl, libxml2, USB), and, as Arch Linux,
-- the udev rules and hwdb generated from the camera list
-- (print-camera-list), without the check-ptp-camera helper. Built with
-- upstream's configure (the release tarball; Arch's 2.5.34 git build uses
-- Meson with the same libraries). Split into:
--   main: libgphoto2.so.6, libgphoto2_port.so.12, the camera and port
--         drivers, udev rules and hwdb
--   dev:  the headers, .so links, pkg-config files and gphoto2-config scripts
--   docs: the Doxygen API reference (with Graphviz's graphs) and the
--         camera drivers' notes, as Arch's libgphoto2-docs

metadata({
	name = "libgphoto2",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Digital camera access library",
	website = "http://www.gphoto.org/",
	git = "https://github.com/gphoto/libgphoto2",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The gPhoto project",
		website = "http://www.gphoto.org/",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libgphoto2.so", "libgphoto2_port.so" },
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
			libs = { "libgphoto2.so.6", "libgphoto2_port.so.12" },
			hints = { dnf = "libgphoto2", pacman = "libgphoto2", apt = "libgphoto2-6t64" },
		},
	},
	tags = { "c", "library", "camera", "usb", "photo" },
	sources = {
		{
			-- SourceForge often sends CI another file, also for the signature.
			url = {
				"https://github.com/gphoto/libgphoto2/releases/download/v" .. version .. "/libgphoto2-" .. version .. ".tar.bz2",
				"https://downloads.sourceforge.net/gphoto/libgphoto2-" .. version .. ".tar.bz2",
				"https://src.fedoraproject.org/repo/pkgs/rpms/libgphoto2/libgphoto2-" .. version .. ".tar.bz2/sha512/"
					.. sha512
					.. "/libgphoto2-"
					.. version
					.. ".tar.bz2",
			},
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
					"zoi:@core/curl",
					-- the API references (found by configure)
					"zoi:@core/doxygen",
					"zoi:@core/gcc",
					"zoi:@core/gd",
					"zoi:@core/gettext",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libtiff:dev",
					"zoi:@core/libtool",
					"zoi:@core/libusb",
					"zoi:@core/libxml2",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/systemd",
					"zoi:@main/graphviz",
					"zoi:@main/libexif:dev",
					-- gdlib.pc requires these.
					"zoi:@core/libwebp:dev",
					"zoi:@core/xorg/libxpm:dev",
					"zoi:@main/libavif:dev",
					"zoi:@main/libheif:dev",
					"zoi:@main/libimagequant:dev",
					"zoi:@main/libraqm:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/curl",
					"zoi:@core/gd",
					"zoi:@core/glibc",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libtiff",
					"zoi:@core/libtool",
					"zoi:@core/libusb",
					"zoi:@core/libxml2",
					"zoi:@core/systemd",
					"zoi:@main/libexif",
				},
			},
			dev = {
				required = {
					"zoi:@main/libexif:dev",
					"zoi:@main/libgphoto2",
				},
			},
			docs = {},
		},
	},
})

local src = "libgphoto2-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libgphoto2.so",
	"usr/lib/libgphoto2_port.so",
	"usr/lib/pkgconfig",
	"usr/bin/gphoto2-config",
	"usr/bin/gphoto2-port-config",
}
local doc_files = { "usr/share/doc" }

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--disable-static",
			"--disable-docs",
			"--with-libcurl",
			"--with-libxml-2.0",
			"--with-gdlib",
			"--with-jpeg",
		})
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[find "$ROOT" -name '*.la' -delete]])
	sh.run(
		[[
		# As Arch Linux: no check-ptp-camera (udev's rules do not call it), and
		# the udev rules and hwdb made from the camera list.
		rm -f "$ROOT/usr/lib/udev/check-ptp-camera"
		camlibs="$(echo "$ROOT"/usr/lib/libgphoto2/*/)"
		test -d "$camlibs"
		export LD_LIBRARY_PATH="$ROOT/usr/lib" CAMLIBS="$camlibs"
		export IOLIBS="$(echo "$ROOT"/usr/lib/libgphoto2_port/*/)"
		install -d "$ROOT/usr/lib/udev/hwdb.d" "$ROOT/usr/lib/udev/rules.d"
		"$SRC/packaging/generic/print-camera-list" hwdb > "$ROOT/usr/lib/udev/hwdb.d/20-gphoto.hwdb"
		"$SRC/packaging/generic/print-camera-list" udev-rules version 201 > "$ROOT/usr/lib/udev/rules.d/40-gphoto.rules"
	]],
		{ SRC = src }
	)
	if sub == "main" then
		files.remove(dev_files)
		files.remove(doc_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "docs" then
		files.keep(doc_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests, then the staged files.
		main = [[
			make -C "$SRC" check
			test -e "$ROOT/usr/lib/libgphoto2.so.6"
			test -e "$ROOT/usr/lib/libgphoto2_port.so.12"
			ls "$ROOT"/usr/lib/libgphoto2/*/ptp2.so >/dev/null
			ls "$ROOT"/usr/lib/libgphoto2_port/*/usb1.so >/dev/null
			grep -q 'ID_GPHOTO2' "$ROOT/usr/lib/udev/hwdb.d/20-gphoto.hwdb"
			grep -q 'ID_GPHOTO2' "$ROOT/usr/lib/udev/rules.d/40-gphoto.rules"
		]],
		dev = [[pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libgphoto2 libgphoto2_port]],
		docs = [[
			test -s "$ROOT/usr/share/doc/libgphoto2/libgphoto2-api.html/index.html"
			# Graphviz's graphs (and their legend).
			find "$ROOT/usr/share/doc/libgphoto2" -name '*__incl.*' -o -name 'graph_legend*' | grep -q .
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
