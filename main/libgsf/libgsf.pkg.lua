local version = ZOI.VERSION or "1.14.61"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file (sha512),
-- and its sha256 GNOME's own checksum file. GNOME publishes no signature for
-- it (Arch Linux builds the git tag, unsigned).
local sha512 =
	"cd055f4d55c775ef95555bf603181dd9ea97bba55f9258130a23ed5e69b84efb9479c96f49d9b2151aa8adb5717093d7e1243288805da674bbef4498e665dd8a"
local series = version:match("^(%d+%.%d+)")

-- The GNOME Structured File library, as Arch Linux builds its libgsf
-- pkgbase: OLE2/MS compound documents, ZIP and the other containers of office
-- documents (zlib, bzip2), gdk-pixbuf thumbnails, the gsf,
-- gsf-office-thumbnailer
-- and gsf-vba-dump tools with their man pages, introspection data and the
-- gtk-doc reference (Arch's libgsf-docs).
-- Split into main (the library, typelib, tools and thumbnailer), dev
-- (headers, .so link, pkg-config file and GIR) and docs.

local sources = {
	{
		url = {
			"https://download.gnome.org/sources/libgsf/" .. series .. "/libgsf-" .. version .. ".tar.xz",
			"https://ftp.gnome.org/pub/GNOME/sources/libgsf/" .. series .. "/libgsf-" .. version .. ".tar.xz",
		},
		sha512 = sha512,
	},
}

metadata({
	name = "libgsf",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Extensible I/O abstraction library for dealing with structured file formats",
	website = "https://gitlab.gnome.org/GNOME/libgsf",
	git = "https://gitlab.gnome.org/GNOME/libgsf",
	license = "GPL-2.0-only AND LGPL-2.1-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jody Goldberg, Morten Welinder and the libgsf contributors",
		website = "https://gitlab.gnome.org/GNOME/libgsf",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "gsf", "gsf-office-thumbnailer", "gsf-vba-dump" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libgsf-1.so" },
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
			libs = { "libgsf-1.so.114" },
			hints = { dnf = "libgsf", pacman = "libgsf", apt = "libgsf-1-114" },
		},
	},
	tags = { "c", "library", "documents", "office" },
	sources = sources,
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bzip2",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/gtk-doc",
					"zoi:@core/libxml2",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/zlib",
					"zoi:@main/gdk-pixbuf2:dev",
				},
			},
		},
	},
	test = {
		required = {
			-- What upstream's tests use (as Arch Linux's checkdepends, without valgrind).
			"zoi:@core/perl/xml-parser",
			"zoi:@core/unzip",
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/bzip2",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libxml2",
					"zoi:@core/zlib",
					"zoi:@main/gdk-pixbuf2",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@core/libxml2",
					"zoi:@main/libgsf",
				},
			},
			docs = {},
		},
	},
})

local src = "libgsf-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libgsf-1.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
}
local docs_files = {
	"usr/share/gtk-doc",
}

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--sysconfdir=/etc",
			"--localstatedir=/var",
			"--disable-static",
			"--enable-introspection",
			"--enable-gtk-doc",
			-- Without it, a missing gdk-pixbuf only gives a warning.
			"--with-gdk-pixbuf",
		})
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[rm -f "$ROOT"/usr/lib/*.la]])
	if sub == "main" then
		files.remove(dev_files)
		files.remove(docs_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "docs" then
		files.keep(docs_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (make check, as Arch Linux's check()), then the
		-- staged tools: a ZIP archive listed by gsf.
		main = [[
			# Without valgrind, this test fails where the others skip (77).
			sed -i '1a exit 77;' "$SRC/tests/t8050-valgrind-regress.pl"
			make -C "$SRC" check
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			readelf -d "$ROOT/usr/lib/libgsf-1.so.114" | grep -q 'libbz2'
			echo hello > gsf-test.txt
			python3 -c 'import zipfile; z = zipfile.ZipFile("gsf-test.zip", "w"); z.write("gsf-test.txt"); z.close()'
			"$ROOT/usr/bin/gsf" list gsf-test.zip | grep -q 'gsf-test.txt'
			test -x "$ROOT/usr/bin/gsf-office-thumbnailer"
			test -f "$ROOT/usr/share/thumbnailers/gsf-office.thumbnailer"
			test -s "$ROOT/usr/lib/girepository-1.0/Gsf-1.typelib"
		]],
		dev = [[
			test -f "$ROOT/usr/include/libgsf-1/gsf/gsf.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libgsf-1)" = "$VER"
		]],
		docs = [[test -d "$ROOT/usr/share/gtk-doc/html/gsf"]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
