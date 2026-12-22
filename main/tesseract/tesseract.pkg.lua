local version = ZOI.VERSION or "5.5.5"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag (what Arch Linux builds); the hash
-- matches Fedora's sources file (SHA512). Upstream signs nothing.
local sha512 =
	"550ec98393e213b49e530e5f3c5f0153c85eeb2bc885d1453320e13aecd37eec2b9260bb411bc78b76592c9ca8c39c35f765bebe04336bc5d1e3e3eab1a6f42b"

-- Tesseract, the OCR engine, as Arch Linux builds it: the library and the
-- tesseract program over @main/leptonica, with OpenMP, curl (images from
-- URLs) and libarchive (packed models), plus the training tools
-- (text2image renders text through Pango and ICU, which are optional at run
-- time as in Arch Linux). The manual pages need asciidoctor, which is not
-- packaged, so they are off (Arch Linux ships none either). The language
-- models come from @main/tesseract-data (English and orientation detection
-- in its main sub-package). Spectacle and Skanpage use it for text
-- recognition. Upstream's unit tests need GoogleTest and test images from
-- git submodules the release does not carry, so test() runs the staged
-- program and checks the staged files.
--   main: the library, programs, training tools and configuration files
--   dev:  the headers, .so link and pkg-config file

metadata({
	name = "tesseract",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "An OCR program",
	website = "https://tesseract-ocr.github.io/",
	git = "https://github.com/tesseract-ocr/tesseract",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Tesseract OCR contributors",
		website = "https://github.com/tesseract-ocr",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {
			"tesseract",
			"ambiguous_words",
			"classifier_tester",
			"cntraining",
			"combine_lang_model",
			"combine_tessdata",
			"dawg2wordlist",
			"lstmeval",
			"lstmtraining",
			"merge_unicharsets",
			"mftraining",
			"set_unicharset_properties",
			"shapeclustering",
			"text2image",
			"unicharset_extractor",
			"wordlist2dawg",
		},
		dev = {},
	},
	sub_provides = {
		main = { "libtesseract.so" },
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
			libs = { "libtesseract.so.5" },
			commands = { "tesseract" },
			hints = { dnf = "tesseract", pacman = "tesseract", apt = "tesseract-ocr" },
		},
	},
	tags = { "c++", "ocr", "text-recognition", "library" },
	sources = {
		{
			url = "https://github.com/tesseract-ocr/tesseract/archive/" .. version .. "/tesseract-" .. version .. ".tar.gz",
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
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/icu",
					"zoi:@core/libarchive",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@main/cairo:dev",
					"zoi:@main/leptonica:dev",
					"zoi:@main/pango:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libgomp",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/libarchive",
					"zoi:@main/leptonica",
					"zoi:@main/tesseract-data",
				},
				optional = {
					"zoi:@core/icu: text2image",
					"zoi:@main/pango: text2image",
					"zoi:@main/tesseract-data:langs: the other languages and the script models",
				},
			},
			dev = {
				required = {
					"zoi:@main/leptonica:dev",
					"zoi:@main/tesseract",
				},
			},
		},
	},
})

local src = "tesseract-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libtesseract.so",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		sh.run([[cd "$SRC" && ./autogen.sh]], { SRC = src })
		-- The manual pages need asciidoctor (not packaged).
		autotools.configure(src, { "--disable-static", "--disable-doc" })
		autotools.as_needed(src)
		autotools.make(src)
		autotools.make(src, { "training" })
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	autotools.install(src, { "training-install" })
	files.remove({ "usr/lib/*.la" })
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
		main = [[
			test -e "$ROOT/usr/lib/libtesseract.so.5"
			readelf -d "$ROOT/usr/lib/libtesseract.so.5" | grep -q 'libleptonica'
			readelf -d "$ROOT/usr/lib/libtesseract.so.5" | grep -q 'libarchive'
			readelf -d "$ROOT/usr/lib/libtesseract.so.5" | grep -q 'libgomp'
			readelf -d "$ROOT/usr/bin/text2image" | grep -q 'libpango'
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/tesseract" --version 2>&1 | grep -q "tesseract $VER"
			test -f "$ROOT/usr/share/tessdata/configs/hocr"
			test -f "$ROOT/usr/share/tessdata/pdf.ttf"
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/tesseract/baseapi.h"
			test -L "$ROOT/usr/lib/libtesseract.so"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion tesseract)" = "$VER"
		]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
