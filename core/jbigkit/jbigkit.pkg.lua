local version = ZOI.VERSION or "2.2"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Alpine Linux's APKBUILD and Fedora's sources file (sha512) for
-- upstream's release tarball. Upstream publishes no signature (Arch Linux
-- builds the git tag, unsigned too).
local sha512 =
	"a247d5a48578ccb677070b70bc27ca42160ec72c99d6ed3d3aacba866842e997625f643667a25ee8259458b58983e71c878b2aedba9f8d1d5bf1195603cdc91d"

-- As Arch Linux builds it: upstream only builds static libraries, so Arch
-- Linux's patch (patches/, the same b2sum as in its PKGBUILD) builds
-- libjbig and libjbig85 as shared libraries and links the PBM tools against
-- them. core because @core/libtiff links it.
-- Split into main (the libraries, the PBM converters and their manual
-- pages) and dev (headers and the unversioned .so links).

metadata({
	name = "jbigkit",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Data compression library and utilities for bi-level high-resolution images",
	website = "https://www.cl.cam.ac.uk/~mgk25/jbigkit/",
	git = "https://www.cl.cam.ac.uk/~mgk25/git/jbigkit",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Markus Kuhn",
		website = "https://www.cl.cam.ac.uk/~mgk25/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "jbgtopbm", "jbgtopbm85", "pbmtojbg", "pbmtojbg85" },
		dev = {},
	},
	sub_provides = {
		main = { "libjbig.so", "libjbig85.so" },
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
			libs = { "libjbig.so.2.2" },
			hints = { dnf = "jbigkit-libs", pacman = "jbigkit", apt = "libjbig0" },
		},
	},
	tags = { "c", "library", "image", "compression", "jbig" },
	sources = {
		{
			url = "https://www.cl.cam.ac.uk/~mgk25/download/jbigkit-" .. version .. ".tar.gz",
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
					"zoi:@core/make",
					"zoi:@core/patch",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@core/jbigkit",
				},
			},
		},
	},
})

local src = "jbigkit-" .. version

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			patch -Np1 -i "$PKGLUADIR/patches/jbigkit-2.2-shared_lib.patch"
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		sh.run([[make -C "$SRC" EXTRA_CFLAGS="${CFLAGS:-}"]], { SRC = src })
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Upstream has no install target: Arch Linux's package().
	sh.run(
		[[
		cd "$SRC"
		install -Dm644 libjbig/*.h -t "$ROOT/usr/include/"
		install -Dm755 libjbig/*.so.* -t "$ROOT/usr/lib/"
		for lib in libjbig.so libjbig85.so; do
			ln -s "$lib.$VER" "$ROOT/usr/lib/$lib"
		done
		install -Dm755 pbmtools/jbgtopbm pbmtools/jbgtopbm85 \
			pbmtools/pbmtojbg pbmtools/pbmtojbg85 -t "$ROOT/usr/bin/"
		install -Dm644 pbmtools/*.1* -t "$ROOT/usr/share/man/man1/"
	]],
		{ SRC = src, VER = version }
	)
	local dev_files = { "usr/include", "usr/lib/libjbig.so", "usr/lib/libjbig85.so" }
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
		-- Upstream's tests (not parallel, as Arch Linux's check()), then a
		-- round trip of a PBM image through the staged tools.
		main = [[
			make -C "$SRC" -j1 test LD_LIBRARY_PATH=../libjbig
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			test -e "$ROOT/usr/lib/libjbig.so.$VER"
			test -e "$ROOT/usr/lib/libjbig85.so.$VER"
			{ printf 'P4\n16 4\n'; printf '\377\000\000\377\252\125\125\252'; } > jbig-test.pbm
			"$ROOT/usr/bin/pbmtojbg" jbig-test.pbm jbig-test.jbg
			"$ROOT/usr/bin/jbgtopbm" jbig-test.jbg jbig-test-out.pbm
			# The headers differ (jbgtopbm pads the size): the pixels don't.
			tail -c 8 jbig-test.pbm > jbig-in.raw
			tail -c 8 jbig-test-out.pbm > jbig-out.raw
			cmp jbig-in.raw jbig-out.raw
		]],
		dev = [[
			test -f "$ROOT/usr/include/jbig.h"
			test -f "$ROOT/usr/include/jbig85.h"
			test -L "$ROOT/usr/lib/libjbig.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
