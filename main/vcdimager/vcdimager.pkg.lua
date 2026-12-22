local version = ZOI.VERSION or "2.0.1"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNU's release tarball; the hash matches Fedora's sources file (SHA512).
-- Arch Linux checks its signature, by R. Bernstein
-- (DAA63BC2582034A02B923D521A8DE5008275EC21), whose key is DSA-1024, which
-- Zoi rejects: the hash is pinned without the signature check.
local sha512 =
	"55a9d235149a35fe26576703c623a2c9a3f7deedd2e42e01271fdf1e1fdf14c51ee040ee3b5d15fe1b5860fbd4cbeb437362b1a1f40187c8d4d691b6b89a2230"

-- VCDImager, the Video CD and Super Video CD authoring and ripping tools
-- that K3b drives for VCD burning, as Arch Linux builds it, with Arch's
-- patch for libxml2 2.14 (patches/libxml214.diff, matching Arch Linux's
-- sha256sums), and upstream's tests.
--   main: the programs, libvcdinfo and the info pages
--   dev:  the headers, the .so link and the pkg-config file

metadata({
	name = "vcdimager",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A full-featured mastering suite for authoring disassembling and analyzing Video CD's and Super Video CD's",
	website = "https://www.gnu.org/software/vcdimager/",
	git = "https://git.savannah.gnu.org/cgit/vcdimager.git",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Herbert Valerio Riedel and Rocky Bernstein",
		website = "https://www.gnu.org/software/vcdimager/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "cdxa2mpeg", "vcd-info", "vcdimager", "vcdxbuild", "vcdxgen", "vcdxminfo", "vcdxrip" },
		dev = {},
	},
	sub_provides = {
		main = { "libvcdinfo.so" },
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
			commands = { "vcdimager", "vcdxrip" },
			hints = { dnf = "vcdimager", pacman = "vcdimager", apt = "vcdimager" },
		},
	},
	tags = { "c", "video-cd", "cd-burning", "multimedia" },
	sources = {
		{
			url = {
				"https://ftpmirror.gnu.org/gnu/vcdimager/vcdimager-" .. version .. ".tar.gz",
				"https://ftp.gnu.org/gnu/vcdimager/vcdimager-" .. version .. ".tar.gz",
			},
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/libxml2",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/popt",
					"zoi:@core/zlib",
					"zoi:@main/libcdio:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/libxml2",
					"zoi:@core/popt",
					"zoi:@main/libcdio",
				},
			},
			dev = {
				required = {
					"zoi:@main/libcdio:dev",
					"zoi:@main/vcdimager",
				},
			},
		},
	},
})

local src = "vcdimager-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/pkgconfig",
	"usr/lib/libvcdinfo.so",
}

function prepare()
	once.run("prepared", function()
		sh.run([[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/libxml214.diff"]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static" })
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	files.remove({ "usr/lib/*.la", "usr/share/info/dir" })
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
		-- Upstream's tests, then the staged programs.
		main = [[
			make -C "$SRC" check
			test -e "$ROOT/usr/lib/libvcdinfo.so.0"
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/vcdimager" --version | grep -q "$VER"
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/vcdxbuild" --version | grep -q "$VER"
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/libvcd/info.h"
			test -L "$ROOT/usr/lib/libvcdinfo.so"
			test -f "$ROOT/usr/lib/pkgconfig/libvcdinfo.pc"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
