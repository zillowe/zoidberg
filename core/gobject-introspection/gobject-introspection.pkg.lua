local version = ZOI.VERSION or "1.86.0"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
local sha512 =
	"a9d2edbe1cea710e10ef1ea8059a45cf5689bace43b5d2a6861809e863a6de7114b4763db8df3916ad6202c9967f48f7997acd0810a86e5e88dea7e0be88b585"
-- GNOME publishes unsigned release tarballs (Arch Linux builds the signed
-- git tag, which needs a checkout). The tarball is pinned by hash; the hash
-- matches Alpine Linux's APKBUILD (sha512), and its sha256 the one GNOME
-- publishes next to it.
local series = version:match("^(%d+%.%d+)")

-- Split as Arch Linux's gobject-introspection pkgbase:
--   main:    g-ir-scanner and the other tools, their Python package
--            (giscanner), the GIR files and the build system support files
--            (Arch's gobject-introspection)
--   libs:    libgirepository-1.0, its headers, pkg-config files, GIR and
--            typelib, and its API reference (Arch's libgirepository)
--   runtime: the other typelibs (Arch's gobject-introspection-runtime)
--
-- Bootstrap with glib2: GLib's own GIR and typelib data (GLib, GObject,
-- Gio, ...) is built by glib2 with this package's scanner, while this
-- package needs GLib. It builds against glib2 as it is built now (with
-- -Dintrospection=disabled, so without that data): it scans the installed
-- GLib headers itself and uses the GLib GIRs it makes only for its own
-- build and tests (they are not installed). Once this package is
-- published, glib2 can be rebuilt with -Dintrospection=enabled (this
-- package as a build dependency) and then installs GLib's GIR and typelib
-- files; this package does not have to be rebuilt after that. Arch Linux's
-- glib_src_dir (a second GLib source tree, so the GLib GIRs it makes carry
-- GLib's doc comments) is not used: those GIRs are not installed.
--
-- Options follow Arch Linux's PKGBUILD (arch-meson, gtk_doc), with cairo
-- (main/cairo; cairo does not use introspection, so no cycle): the
-- cairo-1.0 GIR and typelib are built and the cairo tests run.
-- With Alpine Linux's patch for the scanner's tests with setuptools 84.

metadata({
	name = "gobject-introspection",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Introspection system for GObject-based libraries",
	website = "https://gi.readthedocs.io/",
	git = "https://gitlab.gnome.org/GNOME/gobject-introspection",
	license = "GPL-2.0-or-later AND LGPL-2.0-or-later AND MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The GObject Introspection contributors",
		website = "https://gitlab.gnome.org/GNOME/gobject-introspection",
	},
	sub_packages = { "main", "libs", "runtime" },
	main_subs = { "main" },
	sub_bins = {
		main = {
			"g-ir-annotation-tool",
			"g-ir-compiler",
			"g-ir-doc-tool",
			"g-ir-generate",
			"g-ir-inspect",
			"g-ir-scanner",
		},
		libs = {},
		runtime = {},
	},
	sub_provides = {
		main = {},
		libs = { "libgirepository-1.0.so" },
		runtime = {},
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
			commands = { "g-ir-scanner" },
			hints = {
				dnf = "gobject-introspection-devel",
				pacman = "gobject-introspection",
				apt = "gobject-introspection",
			},
		},
		libs = {
			libs = { "libgirepository-1.0.so.1" },
			hints = {
				dnf = "gobject-introspection",
				pacman = "libgirepository",
				apt = "libgirepository-1.0-1",
			},
		},
		runtime = {
			hints = { pacman = "gobject-introspection-runtime" },
		},
	},
	tags = { "c", "library", "gnome", "glib", "devel" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/gobject-introspection/"
					.. series
					.. "/gobject-introspection-"
					.. version
					.. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/gobject-introspection/"
					.. series
					.. "/gobject-introspection-"
					.. version
					.. ".tar.xz",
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
					"zoi:@core/bison",
					"zoi:@core/flex",
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					-- The API reference of libgirepository (gtk_doc).
					"zoi:@core/gtk-doc",
					"zoi:@core/libffi",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					-- g-ir-doc-tool (the doctool feature).
					"zoi:@core/python/mako",
					"zoi:@core/python/markdown",
					"zoi:@core/python/setuptools",
					"zoi:@core/tar",
					"zoi:@core/xz",
					"zoi:@main/cairo:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/glibc",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/gobject-introspection:runtime",
					"zoi:@core/libffi",
					"zoi:@core/python",
					"zoi:@core/python/mako",
					"zoi:@core/python/markdown",
					"zoi:@core/python/setuptools",
				},
			},
			libs = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libffi",
				},
			},
			runtime = {
				required = {
					"zoi:@core/gobject-introspection:libs",
				},
			},
		},
	},
})

local src = "gobject-introspection-" .. version

-- The files Arch Linux moves to libgirepository, and to
-- gobject-introspection-runtime (the typelibs directory, without the one
-- libgirepository keeps).
local libs_files = {
	"usr/include/gobject-introspection-1.0",
	"usr/lib/libgirepository-1.0.so*",
	"usr/lib/pkgconfig/gobject-introspection*-1.0.pc",
	"usr/lib/girepository-1.0/GIRepository-2.0.typelib",
	"usr/share/gir-1.0/GIRepository-2.0.gir",
	"usr/share/gtk-doc",
}

function prepare()
	once.run("prepared", function()
		sh.run(
			[[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/0001-tests-setuptools-84.patch"]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dcairo=enabled",
			"-Ddoctool=enabled",
			"-Dgtk_doc=true",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"
	-- Each sub-package installs everything and keeps its own files.
	meson.install("build")
	if sub == "libs" then
		files.keep(libs_files)
	elseif sub == "runtime" then
		files.keep({ "usr/lib/girepository-1.0" })
		files.remove({ "usr/lib/girepository-1.0/GIRepository-2.0.typelib" })
	else
		files.remove(libs_files)
		files.remove({ "usr/lib/girepository-1.0" })
		-- Byte-compiled scanner modules, as Arch Linux ships them.
		sh.run([[
			python -m compileall -d /usr/lib/gobject-introspection "$ROOT/usr/lib/gobject-introspection"
			python -O -m compileall -d /usr/lib/gobject-introspection "$ROOT/usr/lib/gobject-introspection"
		]])
	end
	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.GPL")
	zlicense(src .. "/COPYING.LGPL")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "runtime" then
		sh.run([[
			ls "$ROOT"/usr/lib/girepository-1.0/*.typelib >/dev/null
			test ! -e "$ROOT/usr/lib/girepository-1.0/GIRepository-2.0.typelib"
			test -f "$ROOT/usr/lib/girepository-1.0/cairo-1.0.typelib"
		]])
		return true
	end
	if sub == "libs" then
		-- A typelib compiled from a small GIR (it includes no other
		-- namespace, so GLib's typelibs are not needed) is loaded with the
		-- staged library, which finds its function and calls it through
		-- libffi in a library built here.
		sh.run([[
			compiler="$PWD/build/tools/g-ir-compiler"
			w="$(mktemp -d "$PWD/gi-libs-test.XXXXXX")"
			cd "$w"
			cat > Zoi-1.0.gir <<'XML'
<?xml version="1.0"?>
<repository version="1.2" xmlns="http://www.gtk.org/introspection/core/1.0"
            xmlns:c="http://www.gtk.org/introspection/c/1.0">
  <namespace name="Zoi" version="1.0" shared-library="libzoi.so"
             c:identifier-prefixes="Zoi" c:symbol-prefixes="zoi">
    <function name="add" c:identifier="zoi_add">
      <return-value transfer-ownership="none"><type name="gint" c:type="int"/></return-value>
      <parameters>
        <parameter name="a" transfer-ownership="none"><type name="gint" c:type="int"/></parameter>
        <parameter name="b" transfer-ownership="none"><type name="gint" c:type="int"/></parameter>
      </parameters>
    </function>
  </namespace>
</repository>
XML
			"$compiler" Zoi-1.0.gir -o Zoi-1.0.typelib
			printf 'int zoi_add(int a, int b) { return a + b; }\n' > zoi.c
			gcc -shared -fPIC zoi.c -o libzoi.so
			cat > t.c <<'C'
#include <girepository.h>
int main(void)
{
	GError *err = NULL;
	GIRepository *repo = g_irepository_get_default();
	g_irepository_prepend_search_path(".");
	if (!g_irepository_require(repo, "Zoi", "1.0", 0, &err))
		return 1;
	GIBaseInfo *f = g_irepository_find_by_name(repo, "Zoi", "add");
	if (!f || g_base_info_get_type(f) != GI_INFO_TYPE_FUNCTION)
		return 2;
	GIArgument in[2], out;
	in[0].v_int = 2;
	in[1].v_int = 40;
	if (!g_function_info_invoke((GIFunctionInfo *)f, in, 2, NULL, 0, &out, &err))
		return 3;
	return out.v_int == 42 ? 0 : 4;
}
C
			gcc t.c -o t -Wno-deprecated-declarations \
				-I"$ROOT/usr/include/gobject-introspection-1.0" $(pkg-config --cflags gobject-2.0) \
				-L"$ROOT/usr/lib" -lgirepository-1.0 $(pkg-config --libs gobject-2.0)
			LD_LIBRARY_PATH="$ROOT/usr/lib:$PWD" ./t
			test -f "$ROOT/usr/lib/pkgconfig/gobject-introspection-1.0.pc"
			cd - >/dev/null
			rm -rf "$w"
		]])
		return true
	end

	-- Upstream's tests, as Arch Linux runs them (with the GLib GIRs the
	-- build made); then the staged scanner package and its C extension
	-- load, and the GIR files and autotools macros are there.
	meson.test("build")
	sh.run([[
		PYTHONPATH="$ROOT/usr/lib/gobject-introspection" python3 -c "$CHECK"
		test -x "$ROOT/usr/bin/g-ir-scanner"
		test -n "$(ls "$ROOT"/usr/share/gir-1.0/*.gir)"
		test -f "$ROOT/usr/share/gir-1.0/cairo-1.0.gir"
		test -f "$ROOT/usr/share/aclocal/introspection.m4"
	]], { CHECK = "import giscanner._giscanner\nfrom giscanner.message import MessageLogger" })
	return true
end
