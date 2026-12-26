local version = ZOI.VERSION or "1.10.5"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream publishes no release tarball or signature; this is GitHub's
-- archive of the v1.10.5 tag, pinned by hash. The hash matches Fedora's
-- sources file (sha512); Arch Linux's sha256sums list the same archive.
local sha512 =
	"94fc972ee304885936d5d8fbc3dadc5feadebf1ab262bb49c9ae9b1eed19c528ed823f4d31c17326340f06a5b7ee28a1817be15ae55c3e9d0c4437cd36b3e49d"

-- The maintained libsixel fork (libsixel/libsixel), as Arch Linux builds
-- it: the SIXEL encoder and decoder library, with JPEG and PNG loading,
-- gdk-pixbuf2 for the other image formats and libcurl for URL inputs, and
-- the img2sixel and sixel2png converters with their manual pages and bash
-- and zsh completions. gd stays off, as in Arch Linux (gdk-pixbuf2 covers
-- its formats). With Fedora's patches (patches/): the bash completion for
-- bash-completion 2.12+ (upstream pull request 89) and the fixes for
-- CVE-2025-9300 and CVE-2025-61146 (from saitoha/libsixel), and one of ours:
-- with glycin's gdk-pixbuf loaders, img2sixel wrote nothing. For timg's and
-- other terminal programs' sixel output.
-- Split into main (the library, the converters, manual pages and
-- completions) and dev (the header, .so link, pkg-config file and
-- libsixel-config).

metadata({
	name = "libsixel",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Encoder and decoder for DEC SIXEL graphics, with the img2sixel and sixel2png converters",
	website = "https://github.com/libsixel/libsixel",
	git = "https://github.com/libsixel/libsixel",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Hayaki Saito and the libsixel contributors",
		website = "https://github.com/libsixel/libsixel",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "img2sixel", "sixel2png" },
		dev = { "libsixel-config" },
	},
	sub_provides = {
		main = { "libsixel.so" },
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
			libs = { "libsixel.so.1" },
			commands = { "img2sixel" },
			hints = { dnf = "libsixel-utils", pacman = "libsixel", apt = "libsixel-bin" },
		},
	},
	tags = { "c", "library", "terminal", "image", "graphics", "sixel" },
	sources = {
		{
			url = "https://github.com/libsixel/libsixel/archive/v" .. version .. "/libsixel-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/glib2:devel",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libpng",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@main/gdk-pixbuf2:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libpng",
					"zoi:@main/gdk-pixbuf2",
				},
			},
			dev = {
				required = {
					-- its .pc file requires theirs
					"zoi:@main/gdk-pixbuf2:dev",
					"zoi:@main/libsixel",
				},
			},
		},
	},
})

local src = "libsixel-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libsixel.so",
	"usr/lib/pkgconfig",
	"usr/bin/libsixel-config",
}

function prepare()
	once.run("patched", function()
		sh.run(
			[[
			for p in "$PKGLUADIR"/patches/*.patch; do
				patch -d "$SRC" -Np1 -i "$p"
			done
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dimg2sixel=enabled",
			"-Dsixel2png=enabled",
			"-Dgdk-pixbuf2=enabled",
			"-Dlibcurl=enabled",
			"-Djpeg=enabled",
			"-Dpng=enabled",
			"-Dgd=disabled",
			"-Dpython=disabled",
			"-Dtests=enabled",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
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
		-- Upstream's tests (Arch Linux's check()), then img2sixel encodes
		-- upstream's PNG, sixel2png decodes it back to a PNG that img2sixel
		-- scales and encodes again, and img2sixel encodes a JPEG.
		main = [[
			meson test -C build --print-errorlogs
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			test -e "$ROOT/usr/lib/libsixel.so.1"
			ls "$ROOT"/usr/share/man/man1/img2sixel.1* >/dev/null
			test -f "$ROOT/usr/share/bash-completion/completions/img2sixel"
			test -f "$ROOT/usr/share/zsh/site-functions/_img2sixel"
			img2sixel="$ROOT/usr/bin/img2sixel"
			sixel2png="$ROOT/usr/bin/sixel2png"
			"$img2sixel" --version | grep -q "$VER"
			"$img2sixel" "$SRC/images/snake.png" > sixel-test.six
			head -c 2 sixel-test.six | grep -q "$(printf '\033P')"
			"$sixel2png" < sixel-test.six > sixel-test.png
			head -c 8 sixel-test.png | grep -q PNG
			"$img2sixel" -w 32 sixel-test.png | grep -q "$(printf '\033P')"
			"$img2sixel" "$SRC/images/snake.jpg" | grep -q "$(printf '\033P')"
			rm -f sixel-test.six sixel-test.png
		]],
		dev = [[
			test -f "$ROOT/usr/include/sixel.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libsixel)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
