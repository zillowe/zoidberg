local version = ZOI.VERSION or "2.90.2"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
local sha512 =
	"a696dff41555d67fba4dd9f9105253886394852b2f4f654e016da87d3c0986592c6994dee3ba6c788c73769814dc5a22fec507145d54612298215144f3397dbf"
-- GNOME publishes unsigned release tarballs (Arch Linux builds the signed
-- git tag instead, which needs a checkout). The tarball, which bundles the
-- gvdb subproject Arch Linux fetches as a submodule, is pinned by hash; the
-- hash matches Alpine Linux's APKBUILD (sha512).

-- As Arch Linux's glib2 pkgbase: `main` is the library and its runtime
-- tools (Arch's glib2), `dev` the code generators and build tools
-- (Arch's glib2-devel) and `docs` the API reference built with gi-docgen
-- (Arch's glib2-docs), built from the same source.
--
-- Build order with gobject-introspection: GLib's own GIR and typelib data
-- (GLib, GObject, Gio, GIRepository, ...) is made here with
-- gobject-introspection's scanner, while gobject-introspection builds
-- against GLib. gobject-introspection was bootstrapped against glib2 built
-- with -Dintrospection=disabled (it scans the installed headers for its
-- own build and installs no GLib GIRs), and is published; this build takes
-- it as a build dependency and installs GLib's GIR and typelib files.
-- gobject-introspection does not have to be rebuilt after that. The API
-- reference (gi-docgen) is made from those GIRs.
metadata({
	name = "glib2",
	repo = "core",
	version = version,
	revision = "9",
	debug = { sub_package = true },
	description = "Low level core library",
	website = "https://gitlab.gnome.org/GNOME/glib",
	git = "https://gitlab.gnome.org/GNOME/glib",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The GLib contributors",
		website = "https://gitlab.gnome.org/GNOME/glib",
	},
	bins = {
		"gapplication",
		"gdbus",
		"gi-compile-repository",
		"gi-decompile-typelib",
		"gi-inspect-typelib",
		"gio",
		"gio-querymodules",
		"glib-compile-resources",
		"glib-compile-schemas",
		"glib-gettextize",
		"gobject-query",
		"gsettings",
	},
	-- Binaries of sub-packages other than the ones above.
	sub_bins = {
		dev = {
			"gdbus-codegen",
			"glib-genmarshal",
			"glib-mkenums",
			"gresource",
			"gtester",
			"gtester-report",
		},
		docs = {},
	},
	provides = {
		"libgio-2.0.so",
		"libgirepository-2.0.so",
		"libglib-2.0.so",
		"libgmodule-2.0.so",
		"libgobject-2.0.so",
		"libgthread-2.0.so",
	},
	sub_provides = {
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
			libs = {
				"libgio-2.0.so.0",
				"libgirepository-2.0.so.0",
				"libglib-2.0.so.0",
				"libgmodule-2.0.so.0",
				"libgobject-2.0.so.0",
				"libgthread-2.0.so.0",
			},
			hints = { dnf = "glib2", pacman = "glib2" },
		},
		dev = {
			commands = { "gtester" },
			hints = { dnf = "glib2-devel" },
		},
	},
	sub_packages = { "main", "dev", "docs" },
	-- dev was called devel before.
	sub_replaces = {
		dev = { "@core/glib2:devel" },
	},
	main_subs = { "main" },
	tags = { "c", "library", "glib" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/glib/" .. (version:match("^(%d+%.%d+)")) .. "/glib-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/glib/" .. (version:match("^(%d+%.%d+)")) .. "/glib-" .. version .. ".tar.xz",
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
					"zoi:@core/dbus",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/elfutils:libelf",
					-- The API reference (-Ddocumentation=true).
					"zoi:@core/gi-docgen",
					-- GLib's GIR and typelib data (-Dintrospection).
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/libffi",
					"zoi:@core/libselinux",
					-- Profiler marks (-Dsysprof=enabled), linked in
					-- statically.
					"zoi:@core/libsysprof-capture",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pcre2",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/python/docutils",
					"zoi:@core/python/packaging",
					"zoi:@core/tar",
					"zoi:@core/util-linux",
					"zoi:@core/util-linux:libs",
					"zoi:@core/xz",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
		sub_packages = {
			main = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/glibc",
					"zoi:@core/libffi",
					"zoi:@core/libselinux",
					-- As Arch Linux: the static capture library is linked
					-- in, and the installed pkg-config files require
					-- sysprof-capture-4.
					"zoi:@core/libsysprof-capture",
					"zoi:@core/pcre2",
					"zoi:@core/util-linux:libs",
					"zoi:@core/zlib",
				},
				-- As Arch Linux (runtime only: neither is needed to build).
				optional = {
					"zoi:@core/glib2:dev: development tools",
					"zoi:@main/dconf: GSettings storage backend",
					"zoi:@main/gnome/gvfs: most gio functionality",
				},
			},
			dev = {
				required = {
					"zoi:@core/elfutils:libelf",
					"zoi:@core/glib2:main",
					"zoi:@core/glibc",
					"zoi:@core/python",
					"zoi:@core/python/packaging",
				},
			},
			docs = {},
		},
	},
})

local src = "glib-" .. version

-- The files Arch Linux moves from glib2 to glib2-devel.
local dev_files = {
	"usr/bin/gdbus-codegen",
	"usr/bin/glib-genmarshal",
	"usr/bin/glib-mkenums",
	"usr/bin/gresource",
	"usr/bin/gtester",
	"usr/bin/gtester-report",
	"usr/share/gdb",
	"usr/share/glib-2.0/gdb",
	"usr/share/glib-2.0/codegen",
	"usr/share/bash-completion/completions/gresource",
	"usr/share/man/man1/gdbus-codegen.1",
	"usr/share/man/man1/glib-genmarshal.1",
	"usr/share/man/man1/glib-mkenums.1",
	"usr/share/man/man1/gresource.1",
	"usr/share/man/man1/gtester.1",
	"usr/share/man/man1/gtester-report.1",
}

function prepare()
	-- Arch Linux's patches: quiet glib-compile-schemas deprecation warnings
	-- (noise in the schema hook), and ghostty and ptyxis in the list of
	-- known terminals (downstream only).
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			for p in "$PKGLUADIR"/patches/00*.patch; do
				patch -Np1 -i "$p"
			done
		]],
			{ SRC = src }
		)
	end)
end

function build()
	-- Options follow Arch Linux's PKGBUILD (arch-meson): the API
	-- documentation (gi-docgen), GIR and typelib data for GLib's own
	-- libraries (gobject-introspection's scanner) and sysprof marks
	-- (libsysprof-capture). Extra debug information for GLib's macros and
	-- fat LTO objects for the static libraries, as in Arch Linux.
	once.run("built", function()
		-- meson setup is run here rather than through the meson module
		-- (with its options) because it must see the extra flags.
		sh.run(
			[[
			export CFLAGS="${CFLAGS:-} -g3 -ffat-lto-objects"
			export CXXFLAGS="${CXXFLAGS:-} -g3 -ffat-lto-objects"
			meson setup "$SRC" build \
				--prefix=/usr \
				--libdir=lib \
				--libexecdir=lib \
				--sbindir=bin \
				--buildtype=plain \
				--auto-features=enabled \
				--wrap-mode=nodownload \
				-Db_pie=true \
				-Dpython.bytecompile=1 \
				--default-library=both \
				-Ddocumentation=true \
				-Ddtrace=disabled \
				-Dglib_debug=disabled \
				-Dintrospection=enabled \
				-Dman-pages=enabled \
				-Dselinux=enabled \
				-Dsysprof=enabled \
				-Dsystemtap=disabled
		]],
			{ SRC = src }
		)
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"
	-- Each sub-package installs everything and keeps its own files.
	meson.install("build")
	if sub == "docs" then
		files.keep({ "usr/share/doc" })
	elseif sub == "dev" then
		files.keep(dev_files)
		-- Byte-compiled codegen modules, as Arch Linux ships them.
		sh.run([[
			python -m compileall -d /usr/share/glib-2.0/codegen "$ROOT/usr/share/glib-2.0/codegen"
			python -O -m compileall -d /usr/share/glib-2.0/codegen "$ROOT/usr/share/glib-2.0/codegen"
		]])
	else
		files.remove(dev_files)
		sh.run([[
			rm -rf "$ROOT/usr/share/doc"
			# Directory for GIO modules of other packages, kept when empty.
			mkdir -p "$ROOT/usr/lib/gio/modules"
			touch "$ROOT/usr/lib/gio/modules/.keep"
		]])
		-- Arch Linux's pacman hooks: refresh the GIO module cache and the
		-- compiled GSettings schemas when other packages change them, and
		-- remove both with glib2.
		for _, hook in ipairs({
			"gio-querymodules",
			"gio-remove-module-cache",
			"glib-compile-schemas",
			"glib-remove-compiled-schemas",
		}) do
			zcp("${pkgluadir}/hooks/" .. hook .. ".hook.yaml", "${pkgstore}/hooks/" .. hook .. ".hook.yaml")
		end
	end
	-- Every sub-package carries the license; the API reference also its own
	-- (public domain), as Arch Linux's glib2-docs.
	-- COPYING is a link to this file.
	zlicense(src .. "/LICENSES/LGPL-2.1-or-later.txt")
	if sub == "docs" then
		zlicense(src .. "/docs/reference/COPYING", "COPYING.docs")
	end
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "docs" then
		-- gi-docgen's pages for GLib, GObject and GIO.
		sh.run([[
			for d in glib-2.0 gobject-2.0 gio-2.0; do
				test -s "$ROOT/usr/share/doc/$d/index.html"
			done
		]])
		return true
	end
	if sub == "dev" then
		-- gdbus-codegen generates C bindings from a D-Bus interface, and
		-- glib-mkenums runs.
		sh.run([[
			export PATH="$ROOT/usr/bin:$PATH"
			w="$(mktemp -d "$PWD/glib2-dev-test.XXXXXX")"
			cd "$w"
			cat > i.xml <<'XML'
<node>
  <interface name="org.example.Zoi">
    <method name="Hello"><arg type="s" direction="out"/></method>
  </interface>
</node>
XML
			gdbus-codegen --generate-c-code zoi --c-namespace Ex --interface-prefix org.example. i.xml
			grep -q ex_zoi_call_hello zoi.h
			test -s zoi.c
			glib-mkenums --version
			cd - >/dev/null
			rm -rf "$w"
		]])
		return true
	end

	-- Upstream's tests, as Arch Linux runs them (without the flaky and
	-- slow suites). Arch's desktop-file-utils and shared-mime-info are not
	-- packaged here (glib2 is below them); a test that needs them will
	-- show on CI.
	-- The D-Bus tests need a machine ID, which a clean build root lacks.
	sh.run([[
		if [ ! -s /etc/machine-id ] && [ ! -s /var/lib/dbus/machine-id ]; then
			mkdir -p /var/lib/dbus
			dbus-uuidgen > /var/lib/dbus/machine-id
		fi
	]])
	meson.test("build", { "--no-suite", "flaky", "--no-suite", "slow" })

	-- Then a program built against the staged libraries: a hash table, a
	-- GVariant round trip and a file written and read back through GIO.
	sh.run([[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		"$ROOT/usr/bin/gio" version | grep -qxF "$VER"
		test -e "$ROOT/usr/lib/libgirepository-2.0.so"
		# GLib's own introspection data (-Dintrospection).
		for n in GLib-2.0 GObject-2.0 Gio-2.0 GIRepository-3.0; do
			test -s "$ROOT/usr/share/gir-1.0/$n.gir"
			test -s "$ROOT/usr/lib/girepository-1.0/$n.typelib"
		done
		# Sysprof support: the pkg-config files require the capture library.
		cat "$ROOT"/usr/lib/pkgconfig/g*-2.0.pc | grep -q sysprof-capture
		w="$(mktemp -d "$PWD/glib2-test.XXXXXX")"
		cd "$w"
		cat > t.c <<'C'
#include <gio/gio.h>
#include <string.h>
int main(void)
{
	GHashTable *h = g_hash_table_new(g_str_hash, g_str_equal);
	g_hash_table_insert(h, "a", "1");
	g_assert_cmpstr(g_hash_table_lookup(h, "a"), ==, "1");
	g_hash_table_unref(h);

	GVariant *v = g_variant_parse(NULL, "(1, 'zoi')", NULL, NULL, NULL);
	g_assert_nonnull(v);
	gchar *t = g_variant_print(v, FALSE);
	g_assert_cmpstr(t, ==, "(1, 'zoi')");
	g_free(t);
	g_variant_unref(v);

	GFile *f = g_file_new_for_path("hello.txt");
	g_assert_true(g_file_replace_contents(f, "hi", 2, NULL, FALSE, 0, NULL, NULL, NULL));
	gchar *data;
	gsize len;
	g_assert_true(g_file_load_contents(f, NULL, &data, &len, NULL, NULL));
	g_assert_cmpmem(data, len, "hi", 2);
	g_free(data);
	g_object_unref(f);
	return 0;
}
C
		gcc t.c -o t \
			-I"$ROOT/usr/include/glib-2.0" -I"$ROOT/usr/lib/glib-2.0/include" \
			-L"$ROOT/usr/lib" -lgio-2.0 -lgobject-2.0 -lglib-2.0
		./t
		cd - >/dev/null
		rm -rf "$w"
	]], { VER = version })
	return true
end
