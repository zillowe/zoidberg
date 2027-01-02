local version = ZOI.VERSION or "1.5.0"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the tag in the maintained fork Arch Linux and Fedora
-- build (mircomir/jxrlib); the hash matches Fedora's sources file
-- (SHA512). Upstream signs nothing. Arch Linux builds 1.4.10 from the git
-- tag, and no tarball hash of 1.4.10 is published anywhere, so this is
-- 1.4.9, the newest release with one (1.4.10 adds two decoder fixes for
-- assertion failures on malformed files).
local sha512 =
	"f3beafa78f2356c22f2e7a65a83fd8b25684a2fd78d23e7f384865df3404659e707641498a01901dd202ab1bf59854907600172f1884d787d7f2652662499f2e"

-- jxrlib, the JPEG XR reference codec (Microsoft's porting kit), as Arch
-- Linux builds it: upstream's Makefile, shared (SHARED=1, with the
-- distribution's compiler flags), installed into /usr with the JxrEncApp
-- and JxrDecApp tools and the pkg-config file. KDE's image format plugins
-- (@main/kde/kimageformats) read and write JPEG XR with it. Upstream's
-- libraries have no soname, so programs link libjpegxr.so and
-- libjxrglue.so themselves: they stay in main, and dev holds the headers
-- and the pkg-config file.

metadata({
	name = "jxrlib",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Open source implementation of jpegxr",
	website = "https://github.com/mircomir/jxrlib",
	git = "https://github.com/mircomir/jxrlib",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Microsoft Corporation and the jxrlib contributors",
		website = "https://github.com/mircomir/jxrlib",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "JxrEncApp", "JxrDecApp" },
		dev = {},
	},
	sub_provides = {
		main = { "libjpegxr.so", "libjxrglue.so" },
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
			libs = { "libjpegxr.so" },
			hints = { dnf = "jxrlib", pacman = "jxrlib", apt = "libjxr0t64" },
		},
	},
	tags = { "c", "library", "image", "jpeg-xr" },
	sources = {
		{
			url = "https://github.com/mircomir/jxrlib/archive/" .. version .. "/jxrlib-" .. version .. ".tar.gz",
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
					"zoi:@core/python",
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
					"zoi:@main/jxrlib",
				},
			},
		},
	},
})

local src = "jxrlib-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		-- As Arch Linux: the distribution's compiler and linker flags.
		sh.run(
			[[
			cd "$SRC"
			sed -e "s|^CC=cc|CC=cc $CFLAGS $LDFLAGS|" -i Makefile
			# Upstream links libjxrglue.so without libjpegxr.so, whose functions
			# it calls: a program linked with --as-needed that only calls the
			# glue library then lacks them. -z defs proves nothing is missing.
			sed -i -e '/^$(DIR_BUILD)\/libjxrglue\.so:/,/-shared/{
				s|^\($(DIR_BUILD)/libjxrglue\.so:.*\)$|\1 \| $(DIR_BUILD)/libjpegxr.so|
				s|-shared.*|-shared $(OBJ_GLUE) $(OBJ_TEST) -o $@ -Wl,-z,defs -L$(DIR_BUILD) -ljpegxr -lm|
			}' Makefile
			grep -q -- '-z,defs -L$(DIR_BUILD) -ljpegxr' Makefile
			make -j"$(nproc)" SHARED=1 DIR_INSTALL=/usr
		]],
			{ SRC = src }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	sh.run(
		[[
		# Made anew for each sub-package: it names that one's staged root.
		rm -f "$SRC/build/libjxr.pc"
		make -C "$SRC" SHARED=1 DIR_INSTALL="$ROOT/usr" install
		# As Arch Linux: the pkg-config file names /usr, not the staged root.
		sed -e "s|$ROOT||" -i "$ROOT/usr/lib/pkgconfig/libjxr.pc"
	]],
		{ SRC = src }
	)
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- A small image through the staged encoder and decoder.
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			readelf -d "$ROOT/usr/bin/JxrEncApp" | grep -q 'libjxrglue\.so'
			readelf -d "$ROOT/usr/lib/libjxrglue.so" | grep -q 'libjpegxr\.so'
			{ printf 'P6\n16 16\n255\n'; head -c 768 /dev/zero | tr '\0' '\200'; } > zoi.pnm
			"$ROOT/usr/bin/JxrEncApp" -i zoi.pnm -o zoi.jxr -q 1.0
			test -s zoi.jxr
			"$ROOT/usr/bin/JxrDecApp" -i zoi.jxr -o zoi.bmp
			test -s zoi.bmp
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/libjxr/glue/JXRGlue.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libjxr)" = "$VER"
			grep -qx 'prefix=/usr' "$ROOT/usr/lib/pkgconfig/libjxr.pc"
		]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
