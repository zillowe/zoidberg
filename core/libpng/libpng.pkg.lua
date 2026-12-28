local version = ZOI.VERSION or "1.6.59"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
-- Matches Gentoo's Manifest (SHA512) for upstream's release tarball. libpng
-- does not sign its tarballs (Arch Linux builds the signed git tag, which
-- needs a checkout).
local sha512 =
	"e7d9d1b5f7648213ff5daf20789eda9400da7a23af9c9b0a6668e72dae69bd8944fc71c76a5ff2ed70dcb2cb74bb680020763a0a5914120ee5a3910df575fbf6"
local series = "libpng" .. version:gsub("^(%d+)%.(%d+).*$", "%1%2")

-- As Arch Linux builds it, from the release tarball (which ships configure,
-- so autoreconf is not run): the shared library, pngfix and png-fix-itxt,
-- and the png2pnm and pnm2png converters from contrib/pngminus. No APNG patch
-- (Arch Linux does not carry one either).

metadata({
	name = "libpng",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library for reading and writing PNG images",
	website = "http://www.libpng.org/pub/png/libpng.html",
	git = "https://github.com/pnggroup/libpng",
	license = "libpng-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Cosmin Truta and the PNG Reference Library authors",
		website = "http://www.libpng.org/pub/png/libpng.html",
	},
	bins = { "libpng-config", "libpng16-config", "png-fix-itxt", "png2pnm", "pngfix", "pnm2png" },
	-- libpng.pc is a link to libpng16.pc, which Zoi records since 1.42.0.
	provides = { "libpng16.so", "pkgconfig:libpng = " .. version },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libpng16.so.16" },
		hints = { dnf = "libpng", pacman = "libpng" },
	},
	tags = { "c", "library", "image", "png" },
	sources = {
		{
			url = {
				"https://downloads.sourceforge.net/project/libpng/" .. series .. "/" .. version .. "/libpng-" .. version .. ".tar.xz",
				"https://download.sourceforge.net/libpng/libpng-" .. version .. ".tar.xz",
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
					"zoi:@core/make",
					"zoi:@core/sed",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		required = {
			-- libpng-config is a shell script.
			"zoi:@core/bash",
			"zoi:@core/glibc",
			"zoi:@core/zlib",
		},
	},
})

local src = "libpng-" .. version

function build()
	autotools.configure(src, { "--disable-static" })
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run([[rm -f "$ROOT"/usr/lib/*.la]])
	-- As Arch Linux: the pngminus converters, linked with the staged library.
	sh.run(
		[[
		make -C "$SRC/contrib/pngminus" PNGLIB_SHARED="-L$ROOT/usr/lib -lpng" \
			CFLAGS="${CFLAGS:-} -I$PWD/$SRC" LDFLAGS="${LDFLAGS:-}" png2pnm pnm2png
		install -m755 "$SRC/contrib/pngminus/png2pnm" "$SRC/contrib/pngminus/pnm2png" "$ROOT/usr/bin/"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's test suite (as Arch Linux's check()), then a round trip of
	-- upstream's test image through the staged converters.
	sh.run(
		[[
		make -C "$SRC" check
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		test "$("$ROOT/usr/bin/libpng-config" --version)" = "$VER"
		w="$(mktemp -d "$PWD/libpng-test.XXXXXX")"
		"$ROOT/usr/bin/png2pnm" "$SRC/pngtest.png" "$w/t.pnm"
		"$ROOT/usr/bin/pnm2png" "$w/t.pnm" "$w/t.png"
		"$ROOT/usr/bin/pngfix" "$w/t.png"
		rm -rf "$w"
	]],
		{ SRC = src, VER = version }
	)
	return true
end
