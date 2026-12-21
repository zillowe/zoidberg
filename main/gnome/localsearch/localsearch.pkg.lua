local version = ZOI.VERSION or "3.12.0"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file (sha512),
-- and its sha256 GNOME's own checksum file. GNOME publishes no signature
-- for it (Arch Linux builds the git tag, unsigned).
local sha512 =
	"7c128c2ed3e58695786aa87cc24c4d12a16d20efa85ac703041c45b0e458c7f61fae15c1e04dbf9122eddf50c7b3ce9974464f722f97efcf1f1037ba1743edb3"
local series = version:match("^(%d+%.%d+)")

-- LocalSearch (formerly Tracker Miners): GNOME's file system indexer and
-- metadata extractors, which fill the TinySPARQL database behind Files'
-- and the shell's search, built as Arch Linux's localsearch: the file
-- system miner (fanotify), the extractor sandboxed with seccomp and
-- Landlock, writeback, battery detection with UPower, ICU charset
-- detection, systemd user units, bash completion and the manual pages,
-- with these extractors, as Arch Linux: FFmpeg (audio and video), MediaInfo
-- (libmediainfo), CUE sheets (libcue), EXIF, IPTC (libiptcdata), GIF,
-- JPEG, PNG, TIFF, WebP, PDF (Poppler), RAW (gexiv2), XMP (exempi), Office
-- documents (libgsf), EPUB, OOXML and OpenDocument (libzip), playlists
-- (totem-pl-parser), XPS (libgxps), disc images (libosinfo), XML, and the
-- built-in ones (AbiWord, icons, MP3, PostScript, text). Upstream's
-- functional and sandbox tests are not built (Arch Linux does not run them
-- either); Arch's localsearch-testutils (the Python test helpers) are not
-- packaged.

metadata({
	name = "localsearch",
	repo = "main/gnome",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "File system indexer and metadata extractor",
	website = "https://gnome.pages.gitlab.gnome.org/localsearch/",
	git = "https://gitlab.gnome.org/GNOME/localsearch",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Carlos Garnacho, Sam Thursfield and the LocalSearch contributors",
		website = "https://gitlab.gnome.org/GNOME/localsearch",
	},
	bins = { "localsearch" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		commands = { "localsearch" },
		hints = { dnf = "localsearch", pacman = "localsearch" },
	},
	tags = { "c", "daemon", "search", "indexer", "gnome" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/localsearch/" .. series .. "/localsearch-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/localsearch/" .. series .. "/localsearch-" .. version .. ".tar.xz",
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
					"zoi:@core/asciidoc",
					"zoi:@core/bash-completion",
					"zoi:@core/docbook-xsl",
					"zoi:@core/ffmpeg:dev",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/giflib:dev",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/icu",
					"zoi:@core/libgudev",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libpng",
					"zoi:@core/libseccomp",
					"zoi:@core/libtiff:dev",
					"zoi:@core/libwebp:dev",
					"zoi:@core/libxml2",
					"zoi:@core/libxslt",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/systemd",
					"zoi:@main/exempi:dev",
					"zoi:@main/gexiv2:dev",
					"zoi:@main/gnome/tinysparql:dev",
					"zoi:@main/gnome/totem-pl-parser:dev",
					"zoi:@main/libcue:dev",
					"zoi:@main/libexif:dev",
					"zoi:@main/libgsf:dev",
					"zoi:@main/libgxps:dev",
					"zoi:@main/libiptcdata:dev",
					"zoi:@main/libmediainfo:dev",
					"zoi:@main/libosinfo:dev",
					"zoi:@main/libzip:dev",
					"zoi:@main/poppler:dev",
					"zoi:@main/upower:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/ffmpeg:libs",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/giflib",
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/icu",
			"zoi:@core/libgudev",
			"zoi:@core/libjpeg-turbo",
			"zoi:@core/libpng",
			"zoi:@core/libseccomp",
			"zoi:@core/libtiff",
			"zoi:@core/libwebp",
			"zoi:@core/libxml2",
			"zoi:@main/dconf",
			"zoi:@main/exempi",
			"zoi:@main/gexiv2",
			"zoi:@main/gnome/tinysparql",
			"zoi:@main/gnome/totem-pl-parser",
			"zoi:@main/libcue",
			"zoi:@main/libexif",
			"zoi:@main/libgsf",
			"zoi:@main/libgxps",
			"zoi:@main/libiptcdata",
			"zoi:@main/libmediainfo",
			"zoi:@main/libosinfo",
			"zoi:@main/libzip",
			"zoi:@main/poppler:glib",
			"zoi:@main/upower",
		},
	},
})

local src = "localsearch-" .. version

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dlandlock=enabled",
			"-Dfunctional_tests=false",
			"-Dsandbox_tests=false",
			"-Dcue=enabled",
			"-Dgsf=enabled",
			"-Diptc=enabled",
			"-Diso=enabled",
			"-Dlibmediainfo=enabled",
			"-Dplaylist=enabled",
			"-Dxmp=enabled",
			"-Dxps=enabled",
			"-Dzip=enabled",
		})
		meson.compile("build")
	end)
end

function package()
	sh.run([[meson install -C build --no-rebuild --destdir "$ROOT"]])
	-- Arch Linux's localsearch-testutils (Python test helpers), not
	-- packaged.
	files.remove({ "usr/lib/localsearch-3.0/trackertestutils" })
	zlicense(src .. "/COPYING")
end

function test()
	-- The staged command, daemons, extractor modules (those built in) and
	-- units.
	sh.run([[
		export LD_LIBRARY_PATH="$ROOT/usr/lib:$ROOT/usr/lib/localsearch-3.0"
		"$ROOT/usr/bin/localsearch" --version | grep -q "$VER"
		test -x "$ROOT/usr/lib/localsearch-3"
		test -x "$ROOT/usr/lib/localsearch-extractor-3"
		m="$ROOT/usr/lib/localsearch-3.0/extract-modules"
		for e in libav mediainfo disc-generic iso pdf jpeg png tiff gif raw msoffice msoffice-xml oasis epub playlist xps; do
			ls "$m"/libextract-$e.so >/dev/null
		done
		# XMP (exempi) is parsed by the extractor's shared library.
		find "$ROOT/usr/lib/localsearch-3.0" -name '*.so' -exec readelf -d {} + | grep -q 'libexempi'
		# IPTC (libiptcdata) likewise; CUE sheets in the media extractors.
		find "$ROOT/usr/lib/localsearch-3.0" -name '*.so' -exec readelf -d {} + | grep -q 'libiptcdata'
		readelf -d "$m/libextract-mediainfo.so" | grep -q 'libmediainfo'
		readelf -d "$m/libextract-iso.so" | grep -q 'libosinfo'
		readelf -d "$m/libextract-libav.so" | grep -q 'libcue'
		ls "$ROOT"/usr/lib/systemd/user/localsearch*.service >/dev/null
		ls "$ROOT"/usr/share/man/man1/localsearch* >/dev/null
	]], { VER = version })
	return true
end
