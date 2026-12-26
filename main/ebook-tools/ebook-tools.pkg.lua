local version = ZOI.VERSION or "0.2.2"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Alpine Linux's sha512sums
-- (Arch Linux's sha256sums match the same file). Upstream signs nothing.
local sha512 =
	"b4518249835ed7cc672392bf2f8b1c62bc218e41c53663bb26ab34c9e43a99b6b7ae794babdb4bd775e467bb17918703a66ee57c8cf94cb7afc4ba2a7f74816a"

-- As Arch Linux builds it: libepub and einfo, with Arch Linux's patch
-- (patches/0001-crash-fix.patch, upstream bug 8: a table of contents entry
-- without a label crashed the reader), configured with CMake's 3.5 policy
-- floor. lit2epub is left out, as Fedora does: it runs convertlit, which is
-- not packaged. KDE's file metadata extractor (@main/kde/kfilemetadata)
-- reads EPUB files with it. Upstream has no tests, so a small EPUB written
-- in test() is read with the staged einfo.
--   main: libepub and einfo
--   dev:  the header and the .so link

metadata({
	name = "ebook-tools",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Tools for accessing and converting various ebook file formats",
	website = "https://sourceforge.net/projects/ebook-tools/",
	git = "https://sourceforge.net/p/ebook-tools/code/",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Ely Levy",
		website = "https://sourceforge.net/projects/ebook-tools/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "einfo" },
		dev = {},
	},
	sub_provides = {
		main = { "libepub.so" },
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
			libs = { "libepub.so.0" },
			hints = { dnf = "ebook-tools-libs", pacman = "ebook-tools", apt = "libepub0" },
		},
	},
	tags = { "c", "library", "epub", "ebook" },
	sources = {
		{
			-- SourceForge often sends CI another file.
			url = {
				"https://downloads.sourceforge.net/ebook-tools/ebook-tools-" .. version .. ".tar.gz",
				"https://distfiles.macports.org/ebook-tools/ebook-tools-" .. version .. ".tar.gz",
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
					"zoi:@core/cmake",
					"zoi:@core/gcc",
					"zoi:@core/libxml2",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@main/libzip:dev",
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
					"zoi:@main/libzip",
				},
			},
			dev = {
				required = {
					"zoi:@main/ebook-tools",
					"zoi:@main/libzip:dev",
				},
			},
		},
	},
	test = {
		required = {
			-- writes the test EPUB (zipfile)
			"zoi:@core/python",
		},
	},
})

local src = "ebook-tools-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libepub.so",
}

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			for p in "$PKGLUADIR"/patches/*.patch; do
				patch -d "$SRC" -Np2 -i "$p"
			done
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DCMAKE_POLICY_VERSION_MINIMUM=3.5",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	files.remove({ "usr/bin/lit2epub" })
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
		-- A one-chapter EPUB; einfo prints its title.
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			test -e "$ROOT/usr/lib/libepub.so.0"
			readelf -d "$ROOT/usr/lib/libepub.so.0" | grep -q 'libzip\.so'
			w="$(mktemp -d "$PWD/epub-test.XXXXXX")"
			python3 -I - "$w/t.epub" <<'EOF'
import sys, zipfile
opf = """<?xml version="1.0"?>
<package xmlns="http://www.idpf.org/2007/opf" version="2.0" unique-identifier="id">
<metadata xmlns:dc="http://purl.org/dc/elements/1.1/">
<dc:title>Zoi Test Book</dc:title><dc:identifier id="id">zoi-1</dc:identifier><dc:language>en</dc:language>
</metadata>
<manifest><item id="c1" href="c1.xhtml" media-type="application/xhtml+xml"/></manifest>
<spine><itemref idref="c1"/></spine>
</package>"""
container = """<?xml version="1.0"?>
<container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container">
<rootfiles><rootfile full-path="content.opf" media-type="application/oebps-package+xml"/></rootfiles>
</container>"""
with zipfile.ZipFile(sys.argv[1], "w") as z:
    z.writestr("mimetype", "application/epub+zip", compress_type=zipfile.ZIP_STORED)
    z.writestr("META-INF/container.xml", container)
    z.writestr("content.opf", opf)
    z.writestr("c1.xhtml", "<html xmlns='http://www.w3.org/1999/xhtml'><body><p>zoi</p></body></html>")
EOF
			"$ROOT/usr/bin/einfo" "$w/t.epub" | grep -q 'Zoi Test Book'
			rm -rf "$w"
			test ! -e "$ROOT/usr/bin/lit2epub"
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/epub.h"
			test -L "$ROOT/usr/lib/libepub.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
