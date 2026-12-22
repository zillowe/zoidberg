local version = ZOI.VERSION or "0.99.1"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash is GNOME's own checksum file
-- (ministream-0.99.1.sha256sum on download.gnome.org). GNOME publishes no
-- signature for it (Arch Linux builds the signed git tag, which needs a
-- checkout).
local sha256 = "4c863b588fa9a1f8e0bb46a4357cac5737682d82d09229715689145fc34aad83"
local series = version:match("^(%d+%.%d+)")

-- A small parser for a subset of AppStream metadata (component IDs,
-- releases and their notes), which libadwaita's About dialog uses instead
-- of libappstream. Built as Arch Linux's ministream: introspection data,
-- and the as-compare test tool against @main/appstream; upstream's tests
-- run in test() as Arch runs them. Split into main (the library and
-- typelib) and dev (headers, .so link, pkg-config file and GIR).

metadata({
	name = "ministream",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Lightweight alternative to AppStream",
	website = "https://gitlab.gnome.org/GNOME/ministream",
	git = "https://gitlab.gnome.org/GNOME/ministream",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Florian Leander Singer",
		website = "https://gitlab.gnome.org/GNOME/ministream",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libministream.so" },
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
			libs = { "libministream.so.1" },
			hints = { pacman = "ministream" },
		},
	},
	tags = { "c", "library", "appstream", "metadata", "gnome" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/ministream/" .. series .. "/ministream-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/ministream/" .. series .. "/ministream-" .. version .. ".tar.xz",
			},
			sha256 = sha256,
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
					"zoi:@core/libxml2",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					-- The as-compare test tool.
					"zoi:@main/appstream:dev",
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
					"zoi:@main/gnome/ministream",
				},
			},
		},
	},
})

local src = "ministream-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libministream.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
}

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Dtests=true" })
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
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
		-- The staged library parses a component with a release.
		main = [[
			test -e "$ROOT/usr/lib/libministream.so.1"
			ls "$ROOT"/usr/lib/girepository-1.0/Ministream-*.typelib >/dev/null
			cat > ms-test.c <<'EOF'
#include <ministream.h>
#include <string.h>
static const char xml[] =
	"<component type=\"desktop-application\"><id>org.example.Zoi</id>"
	"<name>Zoi</name><releases><release version=\"1.2\"/></releases></component>";
int main(void) {
	GError *e = NULL;
	MsComponent *c = ms_component_new_from_xml_data((const guchar *)xml, sizeof xml - 1, &e);
	if (c == NULL) return 1;
	if (strcmp(ms_component_get_id(c), "org.example.Zoi") != 0) return 2;
	ms_component_unref(c);
	return 0;
}
EOF
			cc -o ms-test ms-test.c -I"$SRC/src" -Ibuild/src -L"$ROOT/usr/lib" -l:libministream.so.1 \
				$(pkg-config --cflags --libs gobject-2.0)
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./ms-test
		]],
		dev = [[
			test -f "$ROOT/usr/include/ministream/ministream.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion ministream)" = "$VER"
			ls "$ROOT"/usr/share/gir-1.0/Ministream-*.gir >/dev/null
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	if sub == "main" then
		-- Upstream's tests, as Arch Linux runs them.
		meson.test("build")
	end
	return true
end
