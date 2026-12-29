-- The release (26.8.3) and LibreOffice's four-part version of its tarballs
-- (26.8.3.1).
local version = ZOI.VERSION or "26.8.3"
local full_version = version .. ".1"
local sh = REQUIRE("sh")

-- The source, help and translations tarballs match Arch Linux's
-- libreoffice-fresh sha256sums; each is also checked against The
-- Document Foundation's signature (the LibreOffice Build Team's key,
-- Arch's validpgpkey).
local tarball_sha256 = {
	["libreoffice"] = "83006a81376988d04a73eaa4dcf44f6f12774a81fd763726406a831905a9de28",
	["libreoffice-help"] = "efb82de9a87daa6bfdc4b3a9bb1c255476f21c6fe5cb8fb7bd6217e6082c72b8",
	["libreoffice-translations"] = "22c191a11907d1c449f27aa2ca976e02abdd98eaf59f823ecf8b35609bf838f0",
}
local signing_key = "C2839ECAD9408FBE9531C3E9F434A1EFAFEEAEA3"

-- The third-party sources LibreOffice builds itself (its "externals"),
-- the tarballs and digests its download.lst names for 26.8.3.1 (and Arch
-- Linux's sha256sums): every one is source code that the build compiles,
-- except OpenSymbol, LibreOffice's own symbol font (data).
local externals = {
	-- MathML to LaTeX XSLT (Math's LaTeX export).
	{ "a7983f859eafb2677d7ff386a023bc40-xsltml_2.1.2.zip", "75823776fb51a9c526af904f1503a7afaaab900fba83eda64f8a41073724c870" },
	-- The C preprocessor of the UNO IDL compiler.
	{ "0168229624cfac409e766913506961a8-ucpp-1.3.2.tar.gz", "983941d31ee8d366085cadf28db75eb1f5cb03ba1e5853b98f12f7f51c63b776" },
	-- HSQLDB 1.8, Base's legacy embedded database (built with Ant).
	{ "17410483b5b5f267aa18b7e00b65e6e0-hsqldb_1_8_0.zip", "d30b13f4ba2e3b6a2d4f020c0dee0a9fb9fc6fbcc2d561f36b78da4bf3802370" },
	-- PDFium: PDF import into Draw and signature verification.
	{ "pdfium-8073.tar.bz2", "a3624f6f0ac46a7e190969d405aa7a07dbc342baf69f81192487575bf64055a5" },
	-- Adobe's font tools (PDF export of Type 1 fonts).
	{ "afdko-4.0.3.tar.gz", "5feed7c2468e25b25fce0479c04af07f4ed2680bc9251bb4c4aef9ec2fba5720" },
	-- The ANTLR 4 C++ runtime (afdko's feature file parser).
	{ "antlr4-cpp-runtime-4.13.2-source.zip", "0ed13668906e86dbc0dcddf30fdee68c10203dea4e83852b4edb810821bee3c4" },
	-- David M. Gay's dtoa (Calc's number conversion).
	{ "dtoa-20180411.tgz", "0082d0684f7db6f62361b76c4b7faba19e0c7ce5cb8e36c4b65fea8281e711b4" },
	-- Firebird 3, Base's embedded database (as Arch, not the system's).
	{ "Firebird-3.0.14.33856-0.tar.bz2", "dce3f26c0f015b3c40f36085f8cc21de58dd568e0f347fdd0fcc7942deda8cff" },
	-- Skia, the rendering backend (Vulkan and raster).
	{ "skia-m147-ad8ecedbfdef9f4ae4b1e73347b6dd56e6637d38.tar.xz", "92f613b60126f9068af02c5eb29abef6931e343888f027d87da100ddf2a003a1" },
	-- Box2D 3.1 (Impress's slide physics animations): LibreOffice's
	-- configure only knows how to use a system Box2D 2.x, so its own copy
	-- is built, as Arch does (@main/box2d is 3.2).
	{ "box2d-3.1.1.tar.gz", "fb6ef914b50f4312d7d921a600eabc12318bb3c55a0b8c0b90608fa4488ef2e4" },
	-- Java-WebSocket (the ScriptForge/Python remote bridge; built with Ant).
	{ "Java-WebSocket-1.6.0.tar.gz", "f3ce29efde338707241d47ab4784b19a1e3658bfa0564b5bc5f80c27e5118728" },
	-- Rhino and BeanShell, the JavaScript and BeanShell macro engines,
	-- compiled by LibreOffice's build from their sources (Arch uses its
	-- rhino and beanshell packages, which repackage upstream's prebuilt
	-- jars; Zoidberg's core and main ship no prebuilt binaries).
	{ "rhino-1.7.15.1.zip", "65599965d82c0e60332601d511dacb0241e796cabfa5550c72bb80c4bf89e8ad" },
	{ "bsh-2.1.1-src.zip", "2248387ceaa319840434a3547a8b2fec12f95a8418ee039ce5ff5726053a139c" },
	-- OpenSymbol, LibreOffice's symbol font (from the extern directory).
	{
		"f543e6e2d7275557a839a164941c0a86e5f2c3f2a0042bfc434c88c6dde9e140-opens___.ttf",
		"f543e6e2d7275557a839a164941c0a86e5f2c3f2a0042bfc434c88c6dde9e140",
		extern = true,
	},
}

-- LibreOffice, as Arch Linux builds libreoffice-fresh, all features on:
-- Writer, Calc, Impress, Draw, Math and Base; the KDE Frameworks 6 / Qt 6,
-- GTK 3 and GTK 4 VCL plug-ins; Skia; GStreamer media; the Java parts
-- (the JDK at /usr/lib/jvm/default, Ant from @main/ant, BeanShell and
-- JavaScript macros, HSQLDB, the Wiki Publisher and NLPSolver
-- extensions); Python scripting with the system Python; Evolution and
-- KDE address books; OpenSSL; LTO; GObject introspection
-- (LibreOfficeKitGtk); the ODK (SDK); the HTML help; and the system's
-- libraries, dictionaries (Hunspell, Hyphen, MyThes in their system
-- directories) and fonts. Arch's patches against overlinking
-- (patches/), its profile.d files (files/), configuration in
-- /etc/libreoffice, the Python bridge in site-packages, AppStream data
-- and the KDE "Create New" templates are taken too.
--
-- Differences from Arch Linux:
--   - Every translation and help language is built from source
--     (--with-lang=ALL, the translations and help tarballs) and split
--     into a sub-package per language, like Arch's libreoffice-fresh-<lang>
--     packages (which repackage upstream's prebuilt language packs).
--   - The VCL plug-ins are sub-packages: KDE users need no GTK, GNOME
--     users no Qt (Arch ships them all in one package).
--   - Embedded OpenType fonts are on (--enable-eot with @main/libeot, as
--     Fedora), and dragonbox, frozen and zxcvbn-c are the system's
--     (@main/dragonbox, @main/frozen, @main/zxcvbn-c); Arch builds
--     LibreOffice's copies of them.
--   - Rhino and BeanShell are built from source by LibreOffice's build
--     (see externals above).
--   - Google Drive: Arch builds with its own Google API client ID, which
--     is for Arch's use only; Zoidberg has none, so LibreOffice's Google
--     Drive remote files are not available (other CMIS servers are).
--   - Export validation (it runs prebuilt Java validators on test output)
--     is off, as Fedora.
--   - The report builder stays off, as Arch.
--   - Grammar checking beyond Lightproof: Writer's LanguageTool Remote
--     can use a local LanguageTool server (@extra/languagetool, its
--     languagetool.service at http://localhost:8081/v2), and Grammalecte's
--     French extension is @main/grammalecte:libreoffice (Fedora's
--     libreoffice-grammalecte); both are optional.
--
-- Upstream's test suite (make check) takes many hours and is commented
-- out in Arch's PKGBUILD; the staged office converts documents headless
-- instead (Writer, Calc, Impress, the PDF export and the Python bridge).
--
-- Sub-packages:
--   main:      the office suite with US English (Arch's libreoffice-fresh)
--   sdk:       the SDK (ODK) and LibreOfficeKit headers
--              (Arch's libreoffice-fresh-sdk)
--   gtk3:      the GTK 3 VCL plug-in and LibreOfficeKitGtk
--   gtk4:      the GTK 4 VCL plug-in and multimedia
--   kf6:       the KDE Frameworks 6 and Qt 6 VCL plug-ins, the KDE
--              configuration backend and Qt multimedia
--   lang-<xx>: the translation (and help, where upstream has one) of a
--              language
--
-- The build is LibreOffice and all its languages: the 2xlarge runner and
-- a 6-hour timeout (Arch's single-language build alone takes hours on 2
-- CPUs).

-- LibreOffice's languages (solenv/inc/langlist.mk's completelangiso),
-- without US English, which is in main.
local languages = {
	"ab", "af", "am", "ar", "as", "ast", "be", "bg", "bn", "bn-IN", "bo", "br",
	"brx", "bs", "ca", "ca-valencia", "ckb", "cs", "cy", "da", "de", "dgo",
	"dsb", "dz", "el", "en-GB", "en-ZA", "eo", "es", "et", "eu", "fa", "fi",
	"fr", "fur", "fy", "ga", "gd", "gl", "gu", "gug", "he", "hsb", "hi", "hr",
	"hu", "hy", "id", "is", "it", "ja", "ka", "kab", "kk", "km", "kmr-Latn",
	"kn", "ko", "kok", "ks", "lb", "lo", "lt", "lv", "mai", "mk", "ml", "mn",
	"mni", "mr", "my", "nb", "ne", "nl", "nn", "nr", "nso", "oc", "om", "or",
	"pa-IN", "pl", "pt", "pt-BR", "ro", "ru", "rw", "sa-IN", "sat", "sat-Olck",
	"sd", "sr-Latn", "si", "sid", "sk", "sl", "sq", "sr", "ss", "st", "sv",
	"sw-TZ", "szl", "ta", "te", "tg", "th", "tl", "tn", "tr", "ts", "tt", "ug",
	"uk", "uz", "ve", "vec", "vi", "xh", "zh-CN", "zh-TW", "zu",
}

-- A language's sub-package name: lang-<code>, in lower case.
local function lang_sub(lang)
	return "lang-" .. lang:lower()
end

local sub_packages = { "main", "sdk", "gtk3", "gtk4", "kf6" }
local sub_bins = {
	main = {
		"libreoffice",
		"lobase",
		"localc",
		"lodraw",
		"loffice",
		"lofromtemplate",
		"loimpress",
		"lomath",
		"loweb",
		"lowriter",
		"soffice",
		"unopkg",
	},
	sdk = {},
	gtk3 = {},
	gtk4 = {},
	kf6 = {},
}
local sub_provides = {
	main = {
		"libreoffice-fresh",
		"libreoffice-en-US",
		-- Libraries of /usr/lib/libreoffice/program the other sub-packages
		-- load. They have no soname, so Zoi does not record them.
		"so:libbasegfxlo.so",
		"so:libcomphelper.so",
		"so:libi18nlangtag.so",
		"so:libi18nutil.so",
		"so:libjvmaccesslo.so",
		"so:libsotlo.so",
		"so:libsvllo.so",
		"so:libtllo.so",
		"so:libucbhelper.so",
		"so:libunoidllo.so",
		"so:libutllo.so",
		"so:libvcllo.so",
		"so:libxmlreaderlo.so",
	},
	sdk = { "libreoffice-sdk", "libreoffice-fresh-sdk" },
	gtk3 = {},
	gtk4 = {},
	kf6 = {},
}
local sub_compat = {
	main = {
		commands = { "soffice", "libreoffice" },
		hints = { dnf = "libreoffice", pacman = "libreoffice-fresh", apt = "libreoffice" },
	},
	sdk = {
		hints = { dnf = "libreoffice-sdk", pacman = "libreoffice-fresh-sdk", apt = "libreoffice-dev" },
	},
	gtk3 = {
		hints = { dnf = "libreoffice-gtk3", apt = "libreoffice-gtk3" },
	},
	gtk4 = {
		hints = { dnf = "libreoffice-gtk4", apt = "libreoffice-gtk4" },
	},
	kf6 = {
		hints = { dnf = "libreoffice-kf6", apt = "libreoffice-kf6" },
	},
}
local lang_runtime = {}
for _, lang in ipairs(languages) do
	local s = lang_sub(lang)
	table.insert(sub_packages, s)
	sub_bins[s] = {}
	sub_provides[s] = { "libreoffice-fresh-" .. lang }
	sub_compat[s] = {
		hints = {
			dnf = "libreoffice-langpack-" .. lang,
			pacman = "libreoffice-fresh-" .. lang,
			apt = "libreoffice-l10n-" .. lang:lower(),
		},
	}
	lang_runtime[s] = { required = { "zoi:@main/libreoffice" } }
end

local base_url = "https://download.documentfoundation.org/libreoffice/src/" .. version .. "/"
local sources = {}
for _, name in ipairs({ "libreoffice", "libreoffice-help", "libreoffice-translations" }) do
	table.insert(sources, {
		url = base_url .. name .. "-" .. full_version .. ".tar.xz",
		sha256 = tarball_sha256[name],
		sig = ".asc",
		keys = { signing_key },
	})
end
for _, e in ipairs(externals) do
	table.insert(sources, {
		url = "https://dev-www.libreoffice.org/" .. (e.extern and "extern/" or "src/") .. e[1],
		sha256 = e[2],
		-- Handed to the build as they are (--with-external-tar).
		extract = false,
	})
end

-- Also the build ID (--with-extra-buildid), which Help > About shows.
local revision = "3"

metadata({
	name = "libreoffice",
	repo = "main",
	version = version,
	revision = revision,
	-- Without the registry's flags for link-time optimisation: LibreOffice's
	-- build adds its own (--enable-lto).
	build_flags = {
		cflags = { remove = { "-flto=auto", "-ffat-lto-objects" } },
		ldflags = { remove = { "-flto=auto" } },
	},
	debug = { sub_package = true },
	description = "LibreOffice office suite: word processor, spreadsheet, presentations, drawing, math and databases",
	title = "LibreOffice",
	long_description = [[
LibreOffice is an office suite. One package has all of its programs:

- **Writer** for letters, reports and other texts
- **Calc** for spreadsheets
- **Impress** for presentations
- **Draw** for drawings and diagrams
- **Base** for databases
- **Math** for formulas

It saves in the OpenDocument format, opens and saves the files of Microsoft Office, such as DOCX, XLSX and PPTX, and exports documents as PDF.
]],
	screenshots = {
		{ url = "https://hub.libreoffice.org/screenshots/writer-01.png", caption = "Writer, for texts" },
		{ url = "https://hub.libreoffice.org/screenshots/calc-01.png", caption = "Calc, for spreadsheets" },
		{ url = "https://hub.libreoffice.org/screenshots/impress-01.png", caption = "Impress, for presentations" },
		{ url = "https://hub.libreoffice.org/screenshots/draw-01.png", caption = "Draw, for drawings and diagrams" },
		{ url = "https://hub.libreoffice.org/screenshots/base-01.png", caption = "Base, for databases" },
		{ url = "https://hub.libreoffice.org/screenshots/math-01.png", caption = "Math, for formulas" },
	},
	categories = { "office" },
	website = "https://www.libreoffice.org/",
	git = "https://git.libreoffice.org/core",
	license = "MPL-2.0 AND LGPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Document Foundation",
		website = "https://www.documentfoundation.org/",
	},
	sub_packages = sub_packages,
	main_subs = { "main" },
	sub_bins = sub_bins,
	sub_provides = sub_provides,
	sub_backup = {
		main = {
			"etc/libreoffice/sofficerc",
			"etc/libreoffice/bootstraprc",
			"etc/libreoffice/psprint.conf",
			"etc/profile.d/libreoffice-fresh.sh",
			"etc/profile.d/libreoffice-fresh.csh",
		},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	ci = {
		-- LibreOffice with every language and help: hours even on the
		-- 2xlarge runner. 6 hours, an hour more than the usual large-build
		-- timeout (see the note above).
		tags = {
			["linux-amd64"] = "saas-linux-2xlarge-amd64",
			linux = "saas-linux-2xlarge-amd64",
		},
		timeout = "6h",
	},
	types = { "source" },
	quiet = { "build" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = sub_compat,
	tags = { "office", "word-processor", "spreadsheet", "presentation", "gui" },
	sources = sources,
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/bison",
					"zoi:@core/bluez:dev",
					"zoi:@core/curl",
					"zoi:@core/dbus",
					"zoi:@core/doxygen",
					"zoi:@core/expat",
					"zoi:@core/flex",
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					"zoi:@core/gcc",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gperf",
					"zoi:@core/gpgme",
					"zoi:@core/harfbuzz:icu",
					"zoi:@core/icu",
					"zoi:@core/lcms2:dev",
					"zoi:@core/libffi",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libpng",
					"zoi:@core/libtiff:dev",
					"zoi:@core/libtool",
					"zoi:@core/libwebp:dev",
					"zoi:@core/libxml2",
					"zoi:@core/libxslt",
					"zoi:@core/llvm:clang",
					"zoi:@core/make",
					"zoi:@core/mariadb-connector-c",
					"zoi:@core/nspr",
					"zoi:@core/nss",
					"zoi:@core/openjpeg2:dev",
					"zoi:@core/openldap:libs",
					"zoi:@core/openssl",
					"zoi:@core/patch",
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
					"zoi:@core/postgresql:libs",
					"zoi:@core/python",
					"zoi:@core/python/lxml",
					"zoi:@core/python/setuptools",
					"zoi:@core/unixodbc",
					"zoi:@core/unzip",
					"zoi:@core/xmlsec",
					"zoi:@core/xorg/libice:dev",
					"zoi:@core/xorg/libsm:dev",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxext:dev",
					"zoi:@core/xorg/libxinerama:dev",
					"zoi:@core/xorg/libxrandr:dev",
					"zoi:@core/xorg/libxt:dev",
					"zoi:@core/zlib",
					"zoi:@main/abseil-cpp:dev",
					"zoi:@main/ant",
					"zoi:@main/argon2:dev",
					"zoi:@main/boost:dev",
					"zoi:@main/cairo:dev",
					"zoi:@main/clucene:dev",
					-- coinmp.pc links libCbcSolver and libCbc.
					"zoi:@main/coin-or/cbc:dev",
					-- configure asks for coinutils.pc next to coinmp.pc.
					"zoi:@main/coin-or/coinutils:dev",
					"zoi:@main/coin-or/mp:dev",
					"zoi:@main/cppunit:dev",
					"zoi:@main/cups:dev",
					"zoi:@main/dragonbox",
					"zoi:@main/fast-float",
					"zoi:@main/fonts/ttf-carlito",
					"zoi:@main/fonts/ttf-dejavu",
					"zoi:@main/fonts/ttf-liberation",
					"zoi:@main/frozen",
					"zoi:@main/glm",
					"zoi:@main/gnome/gtk3:dev",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gpgmepp:dev",
					"zoi:@main/graphite",
					"zoi:@main/gstreamer/gst-plugins-base:dev",
					"zoi:@main/hunspell:dev",
					"zoi:@main/hyphen",
					"zoi:@main/jdk-openjdk:jdk",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kwindowsystem:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/multimedia:dev",
					"zoi:@main/libabw:dev",
					"zoi:@main/libatomic_ops:dev",
					"zoi:@main/libcdr:dev",
					"zoi:@main/libcmis:dev",
					"zoi:@main/libe-book:dev",
					"zoi:@main/libeot:dev",
					"zoi:@main/libepoxy",
					"zoi:@main/libepubgen:dev",
					"zoi:@main/libetonyek:dev",
					"zoi:@main/libexttextcat:dev",
					"zoi:@main/libfreehand:dev",
					"zoi:@main/libglvnd",
					"zoi:@main/liblangtag:dev",
					"zoi:@main/libmspub:dev",
					"zoi:@main/libmwaw:dev",
					"zoi:@main/libnumbertext:dev",
					"zoi:@main/libodfgen:dev",
					"zoi:@main/liborcus:dev",
					"zoi:@main/libpagemaker:dev",
					"zoi:@main/libqxp:dev",
					"zoi:@main/librevenge:dev",
					"zoi:@main/libstaroffice:dev",
					"zoi:@main/libtommath:dev",
					"zoi:@main/libvisio:dev",
					"zoi:@main/libwpd:dev",
					"zoi:@main/libwpg:dev",
					"zoi:@main/libwps:dev",
					"zoi:@main/libzmf:dev",
					"zoi:@main/lp_solve:dev",
					"zoi:@main/md4c:dev",
					"zoi:@main/mdds",
					"zoi:@main/mythes:dev",
					"zoi:@main/neon:dev",
					"zoi:@main/pango:dev",
					"zoi:@main/poppler:dev",
					"zoi:@main/raptor:dev",
					"zoi:@main/rasqal:dev",
					"zoi:@main/redland:dev",
					"zoi:@main/sane:dev",
					"zoi:@main/zip",
					"zoi:@main/zxcvbn-c:dev",
					"zoi:@main/zxing-cpp:dev",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/binutils",
			"zoi:@core/python",
			"zoi:@core/unzip",
		},
	},
	runtime = {
		sub_packages = (function()
			local t = {
				main = {
					required = {
						"zoi:@core/curl",
						"zoi:@core/dbus",
						"zoi:@core/expat",
						"zoi:@core/fontconfig",
						"zoi:@core/freetype2",
						"zoi:@core/gcc:libgcc",
						"zoi:@core/gcc:libstdc++",
						"zoi:@core/glib2",
						"zoi:@core/glibc",
						"zoi:@core/gpgme",
						"zoi:@core/harfbuzz",
						"zoi:@core/harfbuzz:icu",
						"zoi:@core/hicolor-icon-theme",
						"zoi:@core/icu",
						"zoi:@core/lcms2",
						"zoi:@core/libjpeg-turbo",
						"zoi:@core/libpng",
						"zoi:@core/libtiff",
						"zoi:@core/libwebp",
						"zoi:@core/libxml2",
						"zoi:@core/libxslt",
						"zoi:@core/nspr",
						"zoi:@core/nss",
						"zoi:@core/openjpeg2",
						"zoi:@core/openldap:libs",
						"zoi:@core/openssl",
						"zoi:@core/python",
						"zoi:@core/xmlsec",
						"zoi:@core/xorg/libice",
						"zoi:@core/xorg/libsm",
						"zoi:@core/xorg/libx11",
						"zoi:@core/xorg/libxext",
						"zoi:@core/xorg/libxinerama",
						"zoi:@core/xorg/libxrandr",
						"zoi:@core/xorg/libxrender",
						"zoi:@core/zlib",
						"zoi:@main/argon2",
						"zoi:@main/boost",
						"zoi:@main/cairo",
						"zoi:@main/clucene",
						"zoi:@main/cups:libs",
						"zoi:@main/gpgmepp",
						"zoi:@main/graphite",
						"zoi:@main/gstreamer/gst-plugins-base:libs",
						"zoi:@main/hunspell",
						"zoi:@main/hyphen",
						"zoi:@main/libabw",
						"zoi:@main/libatomic_ops",
						"zoi:@main/libcdr",
						"zoi:@main/libcmis",
						"zoi:@main/libe-book",
						"zoi:@main/libeot",
						"zoi:@main/libepoxy",
						"zoi:@main/libepubgen",
						"zoi:@main/libetonyek",
						"zoi:@main/libexttextcat",
						"zoi:@main/libfreehand",
						"zoi:@main/libglvnd",
						"zoi:@main/liblangtag",
						"zoi:@main/libmspub",
						"zoi:@main/libmwaw",
						"zoi:@main/libnumbertext",
						"zoi:@main/libodfgen",
						"zoi:@main/liborcus",
						"zoi:@main/libpagemaker",
						"zoi:@main/libqxp",
						"zoi:@main/librevenge",
						"zoi:@main/libstaroffice",
						"zoi:@main/libtommath",
						"zoi:@main/libvisio",
						"zoi:@main/libwpd",
						"zoi:@main/libwpg",
						"zoi:@main/libwps",
						"zoi:@main/libzmf",
						"zoi:@main/lp_solve",
						"zoi:@main/md4c",
						"zoi:@main/mythes",
						"zoi:@main/neon",
						"zoi:@main/pango",
						"zoi:@main/poppler",
						"zoi:@main/raptor",
						"zoi:@main/rasqal",
						"zoi:@main/redland",
						"zoi:@main/xdg-utils",
						"zoi:@main/zxcvbn-c",
						"zoi:@main/zxing-cpp",
					},
					optional = {
						"zoi:@main/libreoffice:kf6: KDE Plasma (Qt 6) integration",
						"zoi:@main/libreoffice:gtk3: GNOME (GTK 3) integration",
						"zoi:@main/libreoffice:gtk4: GTK 4 integration (experimental)",
						"zoi:@main/jdk-openjdk:jre: Java (Base's HSQLDB and wizards, BeanShell and JavaScript macros, extensions)",
						"zoi:@main/coin-or/mp: the CoinMP solver of Calc",
						"zoi:@main/sane: scanner access",
						"zoi:@core/unixodbc: ODBC database connections",
						"zoi:@core/postgresql:libs: the PostgreSQL connector",
						"zoi:@core/mariadb-connector-c: the MySQL/MariaDB connector",
						"zoi:@main/libpaper: the paper size",
						"zoi:@main/hunspell-en: English spell checking",
						"zoi:@main/mythes-en: the English thesaurus",
						"zoi:@main/hyphen:en: English hyphenation",
						"zoi:@extra/languagetool: a local LanguageTool server for LanguageTool Remote grammar checking",
						"zoi:@main/grammalecte:libreoffice: French grammar checking (Grammalecte)",
						"zoi:@main/fonts/ttf-liberation: fonts metric-compatible with Arial, Times New Roman and Courier New",
						"zoi:@main/fonts/ttf-carlito: a font metric-compatible with Calibri",
						"zoi:@main/fonts/ttf-caladea: a font metric-compatible with Cambria",
					},
				},
				sdk = {
					required = {
						"zoi:@core/gcc",
						"zoi:@core/make",
						"zoi:@main/jdk-openjdk:jdk",
						"zoi:@main/libreoffice",
						"zoi:@main/zip",
					},
				},
				gtk3 = {
					required = {
						"zoi:@main/gnome/gtk3",
						"zoi:@main/libreoffice",
					},
				},
				gtk4 = {
					required = {
						"zoi:@main/gnome/gtk4",
						"zoi:@main/libreoffice",
					},
				},
				kf6 = {
					required = {
						"zoi:@main/kde/kconfig",
						"zoi:@main/kde/kcoreaddons",
						"zoi:@main/kde/ki18n",
						"zoi:@main/kde/kio",
						"zoi:@main/kde/kwindowsystem",
						"zoi:@main/kde/qt6/base",
						"zoi:@main/kde/qt6/multimedia",
						"zoi:@main/libreoffice",
					},
				},
			}
			for k, v in pairs(lang_runtime) do
				t[k] = v
			end
			return t
		end)(),
	},
})

local src = "libreoffice-" .. full_version
local prog = "usr/lib/libreoffice/program"

-- The files of each VCL plug-in sub-package (shell patterns, relative to
-- the installation).
local plugin_files = {
	gtk3 = {
		prog .. "/libvclplug_gtk3lo.so",
		prog .. "/liblibreofficekitgtk.so",
		"usr/lib/girepository-1.0/LOKDocView-*.typelib",
		"usr/share/gir-1.0/LOKDocView-*.gir",
	},
	gtk4 = {
		prog .. "/libvclplug_gtk4lo.so",
		prog .. "/libavmediagtk.so",
	},
	kf6 = {
		prog .. "/libvclplug_qt6lo.so",
		prog .. "/libvclplug_kf6lo.so",
		prog .. "/libkf6be1lo.so",
		prog .. "/libavmediaqt6.so",
	},
}

function prepare()
	-- The externals where --with-external-tar finds them, then Arch
	-- Linux's patches.
	local names = {}
	for _, e in ipairs(externals) do
		table.insert(names, e[1])
	end
	sh.run(
		[[
		mkdir -p ext_sources
		for f in $EXTERNALS; do
			ln -sf "$PWD/$f" "ext_sources/$f"
		done
		cd "$SRC"
		for p in 0001-libreoffice-restore-as-needed-after-required-libs.patch \
			0002-sw-writerfilter-drop-release-xmlwriter-reference.patch \
			0003-cui-libxml2-link-only-merged.patch; do
			patch -Np1 -i "$PKGLUADIR/patches/$p"
		done
	]],
		{ SRC = src, EXTERNALS = table.concat(names, " ") }
	)
end

function build()
	sh.run(
		[[
		cd "$SRC"
		# As Arch Linux: the distribution's flags without LibreOffice's own,
		# minimal debug information (-g1), and _FORTIFY_SOURCE=2 (Skia uses
		# malloc_usable_size, which level 3 rejects).
		flags=""
		for i in ${CFLAGS:-}; do
			case "$i" in
				-pipe | -Wall | -Werror* | -fexceptions) continue ;;
			esac
			flags="$flags $i"
		done
		flags="$(printf '%s' "$flags" | sed 's/-g /-g1 /; s/_FORTIFY_SOURCE=3/_FORTIFY_SOURCE=2/')"
		export ARCH_FLAGS="$flags" CFLAGS="$flags" CXXFLAGS="$flags"

		# Zoi sets BUILD_TYPE; configure takes it for LibreOffice's own and stops.
		unset BUILD_TYPE
		./autogen.sh \
			--with-extra-buildid="$VER-$REV" \
			--with-vendor="Zillowe Foundation" \
			--enable-split-app-modules \
			--with-parallelism="$(nproc)" \
			--with-external-tar="$PWD/../ext_sources" \
			--disable-fetch-external \
			--enable-release-build \
			--prefix=/usr --exec-prefix=/usr --sysconfdir=/etc \
			--libdir=/usr/lib --mandir=/usr/share/man \
			--with-lang=ALL \
			--with-help=html \
			--disable-avahi \
			--enable-dbus \
			--enable-evolution2 \
			--enable-gio \
			--disable-gtk3-kde5 \
			--disable-kf5 \
			--disable-qt5 \
			--enable-kf6 \
			--enable-qt6 \
			--enable-gtk3 \
			--enable-gtk4 \
			--enable-introspection \
			--enable-lto \
			--enable-openssl \
			--enable-odk \
			--enable-python=system \
			--enable-scripting-beanshell \
			--enable-scripting-javascript \
			--disable-dconf \
			--disable-report-builder \
			--enable-ext-wiki-publisher \
			--enable-ext-nlpsolver \
			--enable-eot \
			--without-fonts \
			--without-export-validation \
			--with-system-libs \
			--with-system-headers \
			--with-system-libxml \
			--with-system-libcdr \
			--with-system-mdds \
			--without-myspell-dicts \
			--with-system-libvisio \
			--with-system-libcmis \
			--with-system-libmspub \
			--with-system-libexttextcat \
			--with-system-orcus \
			--with-system-liblangtag \
			--with-system-libodfgen \
			--with-system-libmwaw \
			--with-system-libetonyek \
			--with-system-libfreehand \
			--without-system-firebird \
			--with-system-zxing \
			--with-system-libtommath \
			--with-system-libatomic-ops \
			--with-system-libebook \
			--with-system-libabw \
			--with-system-coinmp \
			--with-system-fast-float \
			--with-system-dicts \
			--with-external-dict-dir=/usr/share/hunspell \
			--with-external-hyph-dir=/usr/share/hyphen \
			--with-external-thes-dir=/usr/share/mythes \
			--with-system-cppunit \
			--with-system-graphite \
			--with-system-glm \
			--with-system-libnumbertext \
			--with-system-libwpg \
			--with-system-libwps \
			--with-system-redland \
			--with-system-libzmf \
			--with-system-gpgmepp \
			--with-system-libstaroffice \
			--with-system-boost \
			--with-system-icu \
			--with-system-cairo \
			--with-system-mythes \
			--with-system-clucene \
			--with-system-dragonbox \
			--with-system-frozen \
			--with-system-zxcvbn \
			--with-system-libeot \
			--without-system-jars \
			--without-system-hsqldb \
			--without-system-beanshell \
			--without-system-rhino \
			--without-system-java-websocket \
			--without-junit \
			--without-system-box2d \
			--without-system-libfixmath \
			--without-system-afdko \
			--with-jdk-home=/usr/lib/jvm/default \
			--with-ant-home=/usr/share/ant \
			--disable-dependency-tracking

		# The makefile refuses to build as root unless this says that it runs
		# in a container, as it does here.
		export container=zoi
		touch src.downloaded
		make build
		rm -rf ../fakeinstall
		mkdir ../fakeinstall
		make DESTDIR="$PWD/../fakeinstall" distro-pack-install
	]],
		{ SRC = src, VER = version, REV = revision }
	)
end

-- Copies the paths listed in the file $LIST (relative to the installation)
-- from fakeinstall into $ROOT.
local copy_list = [[
	mkdir -p "$ROOT"
	if [ -s "$LIST" ]; then
		tar -C fakeinstall -cf - --no-recursion -T "$LIST" | tar -C "$ROOT" -xpf -
	fi
]]

-- Lists, in lists/, the files of every sub-package other than main (from
-- LibreOffice's file-lists and the plug-in patterns), once.
local function make_lists()
	local plugin_args = {}
	for sub, pats in pairs(plugin_files) do
		table.insert(plugin_args, sub .. "=" .. table.concat(pats, ":"))
	end
	local langs = {}
	for _, lang in ipairs(languages) do
		table.insert(langs, lang .. "=" .. lang_sub(lang))
	end
	sh.run(
		[[
		test -d lists && exit 0
		mkdir lists.tmp
		fl="$SRC/file-lists"
		# A file list's paths, relative, without RPM-style %dir/%lang/...
		# markers; directories are recreated from the files' paths.
		# Only paths that exist in fakeinstall (the lists are written before
		# the install is final).
		paths() {
			for f in "$@"; do
				test -f "$f" || continue
				grep -v '^%dir' "$f" | awk '{print $NF}' | sed 's|^/||'
			done | while IFS= read -r p; do
				if [ -e "fakeinstall/$p" ] || [ -L "fakeinstall/$p" ]; then
					test -d "fakeinstall/$p" && [ ! -L "fakeinstall/$p" ] && continue
					printf '%s\n' "$p"
				fi
			done
		}
		paths "$fl/sdk_list.txt" "$fl/sdk_doc_list.txt" > lists.tmp/sdk
		for spec in $LANGS; do
			lang="${spec%%=*}"
			sub="${spec#*=}"
			# bin/distro-install-file-lists: lang_<lang>_list.txt, with "_"
			# for "-", holds the translation and the help.
			paths "$fl/lang_$(printf '%s' "$lang" | tr - _)_list.txt" > "lists.tmp/$sub"
			test -s "lists.tmp/$sub" || { echo "no files for $lang" >&2; exit 1; }
		done
		for spec in $PLUGINS; do
			sub="${spec%%=*}"
			pats="${spec#*=}"
			: > "lists.tmp/$sub"
			oldifs="$IFS"; IFS=:
			for pat in $pats; do
				IFS="$oldifs"
				for f in fakeinstall/$pat; do
					test -e "$f" && printf '%s\n' "${f#fakeinstall/}" >> "lists.tmp/$sub"
				done
				IFS=:
			done
			IFS="$oldifs"
			test -s "lists.tmp/$sub" || { echo "no files for $sub" >&2; exit 1; }
		done
		# main: everything else.
		(cd fakeinstall && find . \( -type f -o -type l \) -printf '%P\n') | sort > lists.tmp/all
		cat lists.tmp/sdk lists.tmp/lang-* lists.tmp/gtk3 lists.tmp/gtk4 lists.tmp/kf6 | sort -u > lists.tmp/others
		comm -23 lists.tmp/all lists.tmp/others > lists.tmp/main
		mv lists.tmp lists
	]],
		{
			SRC = src,
			LANGS = table.concat(langs, " "),
			PLUGINS = table.concat(plugin_args, " "),
		}
	)
end

function package(args)
	local sub = (args and args.sub) or "main"
	make_lists()
	sh.run(copy_list, { LIST = "lists/" .. sub })

	if sub == "main" then
		-- Arch Linux's package_libreoffice-fresh() steps.
		sh.run(
			[[
			lo="$ROOT/usr/lib/libreoffice"
			# The configuration in /etc/libreoffice, linked back.
			install -dm755 "$ROOT/etc/libreoffice"
			install -m644 "$lo/program/bootstraprc" "$lo/program/sofficerc" "$ROOT/etc/libreoffice/"
			install -m644 "$lo/share/psprint/psprint.conf" "$ROOT/etc/libreoffice/"
			ln -sf /etc/libreoffice/bootstraprc /etc/libreoffice/sofficerc "$lo/program/"
			ln -sf /etc/libreoffice/psprint.conf "$lo/share/psprint/"
			# The VCL plug-in can be preset.
			install -Dm644 "$PKGLUADIR/files/libreoffice-fresh.sh" "$PKGLUADIR/files/libreoffice-fresh.csh" \
				-t "$ROOT/etc/profile.d/"
			# The Python bridge in site-packages.
			sp="$ROOT$(python3 -c 'import sysconfig; print(sysconfig.get_path("purelib"))')"
			install -dm755 "$sp"
			{
				echo "import sys, os"
				echo "sys.path.append('/usr/lib/libreoffice/program/')"
				echo "os.putenv('URE_BOOTSTRAP', 'vnd.sun.star.pathname:/usr/lib/libreoffice/program/fundamentalrc')"
				cat "$lo/program/uno.py"
			} > "$sp/uno.py"
			rm -f "$lo"/program/uno.py*
			mv -f "$lo"/program/unohelper.py* "$lo"/program/officehelper.py* "$sp/"
			rm -rf "$ROOT/usr/share/libreoffice/sdk"
			# AppStream data.
			install -dm755 "$ROOT/usr/share/metainfo"
			install -m644 "$SRC"/sysui/desktop/appstream-appdata/*.xml "$ROOT/usr/share/metainfo/"
			# KDE's "Create New" templates (FS#61662, from Debian).
			install -dm755 "$ROOT/usr/share/templates/.source"
			install -m644 "$SRC"/extras/source/shellnew/soffice.* "$ROOT/usr/share/templates/.source/"
			for t in Writer:odt:text Calc:ods:spreadsheet Impress:odp:presentation Draw:odg:drawing; do
				app="${t%%:*}"; rest="${t#*:}"; ext="${rest%%:*}"; type="${rest#*:}"
				sed -e "s/@APP@/$app/" -e "s/@EXT@/$ext/" -e "s/@TYPE@/$type/" \
					"$PKGLUADIR/files/soffice-template.desktop.in" > "$ROOT/usr/share/templates/soffice.$ext.desktop"
			done
		]],
			{ SRC = src }
		)
	elseif sub == "gtk3" then
		-- As Arch Linux: LibreOfficeKitGtk for GNOME applications (FS#51887).
		sh.run([[
			install -d "$ROOT/usr/lib"
			ln -sf /usr/lib/libreoffice/program/liblibreofficekitgtk.so "$ROOT/usr/lib/liblibreofficekitgtk.so"
		]])
	elseif sub == "sdk" then
		-- As Arch Linux: the examples are not executable, and the
		-- LibreOfficeKit headers, which the install does not put there, are
		-- also in /usr/include/LibreOfficeKit (FS#48066).
		sh.run(
			[[
			if [ -d "$ROOT/usr/lib/libreoffice/sdk/examples" ]; then
				find "$ROOT/usr/lib/libreoffice/sdk/examples" -type f -exec chmod -x {} +
			fi
			install -d "$ROOT/usr/include/LibreOfficeKit"
			install -m644 "$SRC"/include/LibreOfficeKit/* "$ROOT/usr/include/LibreOfficeKit/"
		]],
			{ SRC = src }
		)
	end

	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.MPL")
	zlicense(src .. "/COPYING.LGPL")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "main" then
		-- The staged office, headless, with a scratch profile: Writer,
		-- Calc and Impress documents converted to OpenDocument and PDF,
		-- the Python-UNO bridge loading, and the system dictionaries'
		-- directories in its configuration.
		sh.run([[
			lo="$ROOT/usr/lib/libreoffice/program"
			w="$(mktemp -d "$PWD/lo-test.XXXXXX")"
			export HOME="$w" SAL_USE_VCLPLUGIN=svp
			profile="-env:UserInstallation=file://$w/profile"
			printf 'Hello from LibreOffice\n' > "$w/t.txt"
			printf 'a,b\n1,2\n3,4\n' > "$w/t.csv"
			cat > "$w/t.fodp" <<'X'
<?xml version="1.0" encoding="UTF-8"?>
<office:document xmlns:office="urn:oasis:names:tc:opendocument:xmlns:office:1.0" xmlns:draw="urn:oasis:names:tc:opendocument:xmlns:drawing:1.0" office:version="1.3" office:mimetype="application/vnd.oasis.opendocument.presentation"><office:body><office:presentation><draw:page draw:name="one"/></office:presentation></office:body></office:document>
X
			cd "$w"
			"$lo/soffice" "$profile" --headless --convert-to odt t.txt
			"$lo/soffice" "$profile" --headless --convert-to pdf t.odt
			"$lo/soffice" "$profile" --headless --convert-to ods t.csv
			"$lo/soffice" "$profile" --headless --convert-to xlsx t.ods
			"$lo/soffice" "$profile" --headless --convert-to odp t.fodp
			test -s t.odt && test -s t.ods && test -s t.xlsx && test -s t.odp
			head -c 5 t.pdf | grep -q '%PDF-'
			unzip -p t.ods content.xml | grep -q '<table:table-cell'
			sp="$(ls -d "$ROOT"/usr/lib/python3*/site-packages)"
			PYTHONPATH="$sp:$lo" URE_BOOTSTRAP="vnd.sun.star.pathname:$lo/fundamentalrc" \
				python3 -c 'import uno, unohelper; print(uno.getComponentContext())'
			cd - >/dev/null
			rm -rf "$w"
			test -f "$ROOT/etc/libreoffice/sofficerc"
			test -f "$ROOT/usr/share/templates/soffice.odt.desktop"
			grep -rq '/usr/share/hunspell' "$ROOT/usr/lib/libreoffice/share/registry" "$ROOT/usr/lib/libreoffice/program" 2>/dev/null
			test ! -e "$lo/libvclplug_gtk3lo.so"
			test ! -e "$lo/libvclplug_qt6lo.so"
		]])
	elseif sub == "sdk" then
		sh.run([[
			# LibreOffice 26.8 installs no .idl files any more, but its
			# distro-install-sdk still links sdk/idl to their old place (the
			# link dangles in Arch Linux's package too).
			test -L "$ROOT/usr/lib/libreoffice/sdk/idl"
			test -x "$ROOT/usr/lib/libreoffice/sdk/bin/unoidl-write"
			test -f "$ROOT/usr/include/libreoffice/sal/config.h"
			test -f "$ROOT/usr/include/LibreOfficeKit/LibreOfficeKit.h"
		]])
	elseif plugin_files[sub] then
		sh.run(
			[[
			f="$ROOT/usr/lib/libreoffice/program/libvclplug_$PLUGIN""lo.so"
			test -e "$f"
			readelf -d "$f" | grep -q "$NEEDS"
		]],
			{
				PLUGIN = (sub == "kf6") and "qt6" or sub,
				NEEDS = ({ gtk3 = "libgtk-3", gtk4 = "libgtk-4", kf6 = "libQt6Widgets" })[sub],
			}
		)
	else
		-- A language: its translations (and help, where there is one).
		sh.run([[
			n="$(find "$ROOT/usr/lib/libreoffice" -type f | wc -l)"
			test "$n" -gt 0
			find "$ROOT/usr/lib/libreoffice" \( -name '*.mo' -o -name '*.xcd' \) | grep -q .
		]])
	end
	return true
end
