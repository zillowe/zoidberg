local version = ZOI.VERSION or "0.20.8"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file (sha512),
-- and its sha256 GNOME's own checksum file. GNOME publishes no signature
-- for it (Arch Linux builds the git tag, unsigned).
local sha512 =
	"9af883bb4b2c25c429271201e634d1851378631b913bab282fe432b2b76a44674111e65caa99269fd403454c87b5474f2567c554bddd0b3ea58ca6e138c311e1"
local series = version:match("^(%d+%.%d+)")

-- GObject collection classes (lists, maps, sets, queues) written in Vala,
-- used by Vala applications (GNOME Boxes' helpers, Geary, elementary
-- applications), built as Arch Linux's libgee with autotools:
-- introspection data and the Vala API. The release tarball carries its
-- configure script and generated C sources, so Arch's autogen.sh (for its
-- git checkout) is not needed. Upstream's test suite is not run, as in
-- Arch Linux (it raises a flood of deliberate traps); test() uses the
-- staged library instead. Split into main (the library and typelib) and
-- dev (headers, .so link, pkg-config file, GIR and vapi).

metadata({
	name = "libgee",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "GObject-based collection library for Vala and C",
	website = "https://gitlab.gnome.org/GNOME/libgee",
	git = "https://gitlab.gnome.org/GNOME/libgee",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jürg Billeter, Maciej Piechotka and the libgee contributors",
		website = "https://gitlab.gnome.org/GNOME/libgee",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libgee-0.8.so" },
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
			libs = { "libgee-0.8.so.2" },
			hints = { dnf = "libgee", pacman = "libgee", apt = "libgee-0.8-2" },
		},
	},
	tags = { "vala", "c", "library", "collections", "gnome" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/libgee/" .. series .. "/libgee-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/libgee/" .. series .. "/libgee-" .. version .. ".tar.xz",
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
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/vala",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/gnome/libgee",
				},
			},
		},
	},
})

local src = "libgee-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libgee-0.8.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
	"usr/share/vala",
}

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static" })
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	files.remove({ "usr/lib/*.la" })
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- A list and a hash map from the staged library, through its C API.
		main = [[
			test -e "$ROOT/usr/lib/libgee-0.8.so.2"
			test -s "$ROOT/usr/lib/girepository-1.0/Gee-0.8.typelib"
			cat > gee-test.c <<'EOF'
#include <gee.h>
#include <string.h>
int main(void) {
	GeeArrayList *l = gee_array_list_new(G_TYPE_STRING, (GBoxedCopyFunc)g_strdup, g_free, NULL, NULL, NULL);
	gee_abstract_collection_add((GeeAbstractCollection *)l, "b");
	gee_abstract_collection_add((GeeAbstractCollection *)l, "a");
	if (gee_abstract_collection_get_size((GeeAbstractCollection *)l) != 2) return 1;
	GeeHashMap *m = gee_hash_map_new(G_TYPE_STRING, (GBoxedCopyFunc)g_strdup, g_free,
		G_TYPE_INT, NULL, NULL, /* hash */ NULL, NULL, NULL, /* key equal */ NULL, NULL, NULL,
		/* value equal */ NULL, NULL, NULL);
	gee_abstract_map_set((GeeAbstractMap *)m, "zoi", GINT_TO_POINTER(7));
	if (GPOINTER_TO_INT(gee_abstract_map_get((GeeAbstractMap *)m, "zoi")) != 7) return 2;
	g_object_unref(m);
	g_object_unref(l);
	return 0;
}
EOF
			cc -o gee-test gee-test.c -I"$SRC/gee" -L"$ROOT/usr/lib" -l:libgee-0.8.so.2 \
				$(pkg-config --cflags --libs gobject-2.0)
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./gee-test
		]],
		dev = [[
			test -f "$ROOT/usr/include/gee-0.8/gee.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion gee-0.8)" = "$VER"
			test -s "$ROOT/usr/share/gir-1.0/Gee-0.8.gir"
			test -f "$ROOT/usr/share/vala/vapi/gee-0.8.vapi"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
