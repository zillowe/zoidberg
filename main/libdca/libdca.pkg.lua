local version = ZOI.VERSION or "0.0.7"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (VideoLAN); the hash matches Fedora's sources
-- file and Gentoo's Manifest. Arch Linux builds the signed git tag.
local sha512 =
	"dae15d77d066687c882833d5bed8d65a585c1fc0277b7276563c89ddd5a83b35389ec94cca445f38af28a9b01430b72647e9afd1b08f030959e711de1a08924a"

-- As Arch Linux builds it: the build system regenerated without the static
-- libdts.a compatibility archive and with the compressed manual page links
-- fixed (Arch's two sed edits), libdca and the dcadec and extract_dca tools
-- (with their dtsdec and extract_dts compatibility links). main has the
-- library and tools; dev the headers, .so link and pkg-config files.

metadata({
	name = "libdca",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library for decoding DTS Coherent Acoustics audio streams",
	website = "https://www.videolan.org/developers/libdca.html",
	git = "https://code.videolan.org/videolan/libdca",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Gildas Bazin, Sam Hocevar and the VideoLAN developers",
		website = "https://www.videolan.org/",
	},
	-- main: libdca.so.0, dcadec and extract_dca
	-- dev: the headers, libdca.so and pkg-config files
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "dcadec", "extract_dca" },
		dev = {},
	},
	sub_provides = {
		main = { "libdca.so" },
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
			libs = { "libdca.so.0" },
			hints = { dnf = "libdca", pacman = "libdca", apt = "libdca0" },
		},
	},
	tags = {
		"c",
		"library",
		"audio",
		"codec",
	},
	sources = {
		{
			url = "https://download.videolan.org/pub/videolan/libdca/" .. version .. "/libdca-" .. version .. ".tar.bz2",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/gcc",
					"zoi:@core/libtool",
					"zoi:@core/make",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@main/libdca",
				},
			},
		},
	},
})

local src = "libdca-" .. version
local dev_files = { "usr/include", "usr/lib/libdca.so", "usr/lib/pkgconfig" }

function prepare()
	once.run("prepared", function()
		sh.run([[
			cd "$SRC"
			sed -i '/libdts.a/d' libdca/Makefile.am
			sed -i '/DESTDIR/ s/\.1/.1.gz/g' src/Makefile.am
			autoreconf -fiv
		]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--sysconfdir=/etc",
			"--localstatedir=/var",
			"--disable-static",
		})
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	files.remove({ "usr/lib/*.la" })
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's checks, then the staged library and tools.
		main = [[
			make -C "$SRC" check
			test -e "$ROOT/usr/lib/libdca.so.0"
			test -x "$ROOT/usr/bin/dcadec"
			test -x "$ROOT/usr/bin/extract_dca"
		]],
		dev = [[
			test -f "$ROOT/usr/include/dca.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libdca)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
