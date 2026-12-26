local version = ZOI.VERSION or "0.56.19"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
local sha512 =
	"68e87db80362243a071b33dd33b35e0b788e6f16fa993bcf1bbf3ccc65fb704fd3be50d41a8d50530328061c55edbe53a4fd094745435b858fd07851e963ef36"
-- GNOME publishes unsigned release tarballs (Arch Linux builds the git tag
-- signed by Rico Tzschichholz, which needs a checkout). The tarball is
-- pinned by hash; the hash matches Alpine Linux's APKBUILD (sha512), and
-- its sha256 the one GNOME publishes next to it.
local series = version:match("^(%d+%.%d+)")

-- As Arch Linux builds it (autotools, --as-needed for the libraries, the
-- manual pages made with help2man), from the release tarball, whose
-- generated C sources build the compiler without an earlier valac (Arch
-- builds the git tag with its own vala), with the Vala manual as a Devhelp
-- book. Valadoc, the documentation generator, is built too (its class
-- diagrams need Graphviz's libgvc); Arch Linux ships it in its one package
-- with graphviz as a dependency, here it is the valadoc sub-package, so the
-- compiler does not need Graphviz:
--   main:    valac, vapigen, vala-gen-introspect, libvala and the manual
--   valadoc: valadoc, libvaladoc and its doclets
-- The GIR files the compiler reads come from gobject-introspection (its
-- girdir, checked at configure time).

metadata({
	name = "vala",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Compiler for the GObject type system",
	website = "https://vala.dev/",
	git = "https://gitlab.gnome.org/GNOME/vala",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jürg Billeter, Raffaele Sandrini, Rico Tzschichholz and the Vala contributors",
		website = "https://gitlab.gnome.org/GNOME/vala",
	},
	sub_packages = { "main", "valadoc" },
	main_subs = { "main" },
	sub_bins = {
		main = {
			"vala",
			"vala-" .. series,
			"vala-gen-introspect",
			"vala-gen-introspect-" .. series,
			"valac",
			"valac-" .. series,
			"vapigen",
			"vapigen-" .. series,
		},
		valadoc = { "valadoc", "valadoc-" .. series },
	},
	sub_provides = {
		main = { "libvala-" .. series .. ".so" },
		valadoc = { "libvaladoc-" .. series .. ".so" },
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
			commands = { "valac" },
			hints = { dnf = "vala", pacman = "vala", apt = "valac" },
		},
		valadoc = {
			commands = { "valadoc" },
			hints = { dnf = "valadoc", pacman = "vala", apt = "valadoc" },
		},
	},
	tags = { "compiler", "vala", "gnome", "glib", "devel" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/vala/" .. series .. "/vala-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/vala/" .. series .. "/vala-" .. version .. ".tar.xz",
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
					"zoi:@core/autoconf-archive",
					"zoi:@core/bison",
					"zoi:@core/flex",
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/help2man",
					"zoi:@core/libxslt",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/tar",
					"zoi:@core/xz",
					-- libgvc, for valadoc.
					"zoi:@main/graphviz:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/bash",
					-- valac compiles the C it generates with gcc, finding
					-- GLib with pkg-config.
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/pkgconf",
				},
			},
			valadoc = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/vala",
					"zoi:@main/graphviz",
					"zoi:@main/graphviz:dev",
				},
			},
		},
	},
})

local src = "vala-" .. version
local valadoc_files = {
	"usr/bin/valadoc",
	"usr/bin/valadoc-" .. series,
	"usr/include/valadoc-" .. series,
	"usr/lib/libvaladoc-" .. series .. ".so*",
	"usr/lib/pkgconfig/valadoc-" .. series .. ".pc",
	"usr/lib/valadoc-" .. series,
	"usr/share/man/man1/valadoc.1",
	"usr/share/man/man1/valadoc-" .. series .. ".1",
	"usr/share/vala/vapi/valadoc-" .. series .. ".deps",
	"usr/share/vala/vapi/valadoc-" .. series .. ".vapi",
	"usr/share/valadoc-" .. series,
}

function build()
	once.run("built", function()
		autotools.configure(src, { "--enable-valadoc" })
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[find "$ROOT/usr/lib" -name '*.la' -delete]])
	if sub == "main" then
		files.remove(valadoc_files)
	elseif sub == "valadoc" then
		files.keep(valadoc_files)
	end
	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "valadoc" then
		-- valadoc documents a small Vala library as HTML, with the class
		-- diagram Graphviz draws.
		sh.run(
			[[
			export LD_LIBRARY_PATH="$SRC/libvaladoc/.libs:$SRC/codegen/.libs:$SRC/vala/.libs"
			w="$(mktemp -d "$PWD/valadoc-test.XXXXXX")"
			cat > "$w/shapes.vala" <<'VALA'
namespace Shapes {
	/** A shape. */
	public abstract class Shape : Object {
		public abstract double area ();
	}
	/** A square. */
	public class Square : Shape {
		public double side { get; set; }
		public override double area () {
			return side * side;
		}
	}
}
VALA
			"$ROOT/usr/bin/valadoc" --doclet "$ROOT/usr/lib/valadoc-$SERIES/doclets/html" \
				--vapidir "$SRC/vapi" --package-name shapes -o "$w/doc" "$w/shapes.vala"
			ls "$w"/doc/shapes/index.htm* >/dev/null
			ls "$w"/doc/shapes/Shapes.Square.htm* >/dev/null
			find "$w/doc" -name '*.png' | grep -q .
			rm -rf "$w"
			readelf -d "$ROOT/usr/lib/libvaladoc-$SERIES.so.0" | grep -q 'libgvc'
		]],
			{ SRC = src, SERIES = series }
		)
		return true
	end
	-- Upstream's compiler unit tests, as Arch Linux runs them; then the
	-- staged valac compiles and runs a GObject program.
	sh.run([[make -C "$SRC/vala" check]], { SRC = src })
	sh.run(
		[[
		export LD_LIBRARY_PATH="$ROOT/usr/lib:$ROOT/usr/lib/vala-$SERIES"
		"$ROOT/usr/bin/valac" --version | grep -qxF "Vala $VER"
		w="$(mktemp -d "$PWD/vala-test.XXXXXX")"
		cd "$w"
		cat > hello.vala <<'VALA'
public class Greeter : Object {
	public string name { get; construct; }
	public Greeter (string name) {
		Object (name: name);
	}
	public string greet () {
		return @"Hello, $name!";
	}
}
int main () {
	var g = new Greeter ("Parlex");
	stdout.printf ("%s\n", g.greet ());
	return g.greet () == "Hello, Parlex!" ? 0 : 1;
}
VALA
		"$ROOT/usr/bin/valac" --vapidir "$ROOT/usr/share/vala-$SERIES/vapi" hello.vala -o hello
		./hello | grep -qxF 'Hello, Parlex!'
		cd - >/dev/null
		rm -rf "$w"
		ls "$ROOT"/usr/share/man/man1/valac.1* >/dev/null
		test -f "$ROOT/usr/lib/pkgconfig/libvala-$SERIES.pc"
		test -s "$ROOT/usr/share/devhelp/books/vala-$SERIES/index.html"
		test ! -e "$ROOT/usr/bin/valadoc"
	]],
		{ VER = version, SERIES = series }
	)
	return true
end
