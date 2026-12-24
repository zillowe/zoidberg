local version = ZOI.VERSION or "4.1.0"
local files = REQUIRE("files")
local sh = REQUIRE("sh")
-- GitHub's archive of the tessdata_fast release tag; the hash matches
-- Fedora's sources file (SHA512) for tesseract-tessdata. Upstream signs
-- nothing.
local sha512 =
	"d5e3461d262e300ebf21abc39d19471a6aabed442eab8fdee772368a02c4fe0d2e5738701e31b2d0777989778c9db0169a57ea89537266bc1ef6ec7c1a4cc3a2"

-- Tesseract's trained models, from tessdata_fast (the fast integer LSTM
-- models, as Fedora ships them; Arch Linux packages the larger tessdata
-- models, one package per language, from the same release). Installed in
-- /usr/share/tessdata, where @main/tesseract looks. The repository's
-- configs, tessconfigs and pdf.ttf entries are links into a Tesseract
-- source tree, so they are left out, as Fedora does (@main/tesseract
-- installs the real files).
--   main:  English and orientation and script detection (osd), what Arch
--          Linux's tesseract needs and what Spectacle and Skanpage use
--   langs: every other language, the equation model and the script models

metadata({
	name = "tesseract-data",
	repo = "main",
	version = version,
	revision = "1",
	description = "Trained models for the Tesseract OCR engine",
	website = "https://github.com/tesseract-ocr/tessdata_fast",
	git = "https://github.com/tesseract-ocr/tessdata_fast",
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
	sub_packages = { "main", "langs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		langs = {},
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
			files = { "/usr/share/tessdata/eng.traineddata" },
			hints = { dnf = "tesseract-langpack-eng", pacman = "tesseract-data-eng", apt = "tesseract-ocr-eng" },
		},
	},
	tags = { "ocr", "tesseract", "data", "language-models" },
	sources = {
		{
			url = "https://github.com/tesseract-ocr/tessdata_fast/archive/"
				.. version
				.. "/tessdata_fast-"
				.. version
				.. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	runtime = {
		sub_packages = {
			langs = {
				required = {
					"zoi:@main/tesseract-data",
				},
			},
		},
	},
})

local src = "tessdata_fast-" .. version
local main_files = {
	"usr/share/tessdata/eng.traineddata",
	"usr/share/tessdata/osd.traineddata",
}

function package(args)
	local sub = (args and args.sub) or "main"

	sh.run(
		[[
		install -d "$ROOT/usr/share/tessdata/script"
		install -m644 "$SRC"/*.traineddata "$ROOT/usr/share/tessdata/"
		install -m644 "$SRC"/script/*.traineddata "$ROOT/usr/share/tessdata/script/"
	]],
		{ SRC = src }
	)
	if sub == "main" then
		files.keep(main_files)
	elseif sub == "langs" then
		files.remove(main_files)
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			test -s "$ROOT/usr/share/tessdata/eng.traineddata"
			test -s "$ROOT/usr/share/tessdata/osd.traineddata"
			test ! -e "$ROOT/usr/share/tessdata/deu.traineddata"
			test ! -e "$ROOT/usr/share/tessdata/configs"
		]],
		langs = [[
			test -s "$ROOT/usr/share/tessdata/deu.traineddata"
			test -s "$ROOT/usr/share/tessdata/equ.traineddata"
			test -s "$ROOT/usr/share/tessdata/script/Latin.traineddata"
			test ! -e "$ROOT/usr/share/tessdata/eng.traineddata"
		]],
	}
	sh.run(checks[sub])
	return true
end
