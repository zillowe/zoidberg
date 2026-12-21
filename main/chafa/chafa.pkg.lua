local version = ZOI.VERSION or "1.18.3"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Fedora's sources file
-- (sha512), and the release is also checked against its signature, made
-- with the key Arch Linux lists for the signed git tag.
local sha512 =
	"912ae06be531c6783b1d9b04186801eae91d52f68d89affc04cfc02791d81388290de4a47b05d74d4072fd3bb7e60e05aeb8f1a6f1b036842bd590abb834b93f"
-- Hans Petter Jansson (listed by Arch Linux).
local signing_keys = {
	"C01EDE5BB0D91E26D003662EC76BB9FEEAD12EA7",
}

-- Image-to-text converter for terminals (symbols, sixels, kitty and iTerm2
-- images), as Arch Linux builds it: libchafa and the chafa program with
-- its loaders (AVIF, HEIF, JPEG, JPEG XL, PNG and GIF, SVG with librsvg,
-- TIFF, WebP and QOI), FreeType for font glyphs, the manual page, the API
-- reference (gtk-doc) and the bash, fish and zsh completions. fastfetch
-- draws its image logos with it.
-- Split into main (the library, chafa, the manual page and completions),
-- dev (headers, .so link and pkg-config file) and docs (the API
-- reference).

metadata({
	name = "chafa",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Image-to-text converter for terminals, with sixel, kitty and iTerm2 output",
	website = "https://hpjansson.org/chafa/",
	git = "https://github.com/hpjansson/chafa",
	license = "LGPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Hans Petter Jansson",
		website = "https://hpjansson.org/chafa/",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "chafa" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libchafa.so" },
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
			libs = { "libchafa.so.0" },
			commands = { "chafa" },
			hints = { dnf = "chafa", pacman = "chafa", apt = "chafa" },
		},
	},
	tags = { "c", "cli", "terminal", "image", "graphics" },
	sources = {
		{
			url = "https://github.com/hpjansson/chafa/releases/download/"
				.. version
				.. "/chafa-"
				.. version
				.. ".tar.xz",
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
					-- The manual page.
					"zoi:@core/docbook-xsl",
					"zoi:@core/freetype2",
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gtk-doc",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libjxl:dev",
					"zoi:@core/libtiff:dev",
					"zoi:@core/libwebp:dev",
					"zoi:@core/libxslt",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@main/libavif:dev",
					"zoi:@main/libheif:dev",
					"zoi:@main/librsvg:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/freetype2",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libjxl",
					"zoi:@core/libtiff",
					"zoi:@core/libwebp",
					"zoi:@main/libavif",
					"zoi:@main/libheif",
					"zoi:@main/librsvg",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/chafa",
				},
			},
			docs = {},
		},
	},
})

local src = "chafa-" .. version
local dev_files = { "usr/include", "usr/lib/libchafa.so", "usr/lib/pkgconfig", "usr/lib/chafa" }

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--disable-static",
			"--enable-man",
			"--enable-gtk-doc",
			"--with-avif",
			"--with-heif",
			"--with-jpeg",
			"--with-jxl",
			"--with-svg",
			"--with-tiff",
			"--with-webp",
		})
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	-- The shell completions (Arch Linux's package()).
	sh.run(
		[[
		make -C "$SRC/tools/completions" PREFIX="$ROOT/usr/share" \
			install-zsh-completion install-fish-completion install-bash-completion
	]],
		{ SRC = src }
	)
	files.remove({ "usr/lib/*.la" })
	if sub == "main" then
		files.remove(dev_files)
		files.remove({ "usr/share/gtk-doc" })
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "docs" then
		files.keep({ "usr/share/gtk-doc" })
	end

	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.LESSER")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests, then chafa draws an SVG, a PNG made from it and
		-- a WebP as symbols, sixels and kitty graphics.
		main = [[
			make -C "$SRC" check
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			test -e "$ROOT/usr/lib/libchafa.so.0"
			ls "$ROOT"/usr/share/man/man1/chafa.1* >/dev/null
			test -f "$ROOT/usr/share/bash-completion/completions/chafa"
			chafa="$ROOT/usr/bin/chafa"
			"$chafa" --version | grep -q "$VER"
			printf '<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32"><circle cx="16" cy="16" r="12" fill="#e66"/></svg>' > chafa-test.svg
			"$chafa" -f symbols -s 16x8 chafa-test.svg | grep -q .
			"$chafa" -f sixels -s 16x8 chafa-test.svg | grep -q "$(printf '\033P')"
			"$chafa" -f kitty -s 16x8 chafa-test.svg | grep -q "$(printf '\033_G')"
			for img in "$SRC"/tests/data/good/*.png "$SRC"/tests/data/good/*.webp "$SRC"/tests/data/good/*.avif; do
				[ -f "$img" ] || continue
				"$chafa" -f symbols -s 16x8 "$img" >/dev/null
			done
		]],
		dev = [[
			test -f "$ROOT/usr/include/chafa/chafa.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion chafa)" = "$VER"
		]],
		docs = [[test -s "$ROOT/usr/share/gtk-doc/html/chafa/index.html"]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
