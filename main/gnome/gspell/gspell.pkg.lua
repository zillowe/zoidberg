local version = ZOI.VERSION or "1.14.6"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash is GNOME's own checksum file
-- (gspell-1.14.6.sha256sum on download.gnome.org). GNOME publishes no
-- signature for it (Arch Linux builds the git tag, unsigned).
local sha256 = "d02a6f1ff3cf324798f184062a6777302ef4b325deab277d8469d3816c69282d"
local series = version:match("^(%d+%.%d+)")

-- Spell checking for GTK 3 text views and entries (Inkscape's text tool,
-- gedit-era applications), on Enchant, built as Arch Linux's gspell: the
-- introspection data, Vala API, gtk-doc API reference and the
-- gspell-app1 test application, without the installed tests.
-- Upstream's tests run on an Xvfb display with the Hunspell provider and
-- the American English dictionary, as Arch Linux's check(); test() also
-- checks a word with the staged library.
-- Split into main (the library, typelib and gspell-app1), dev (headers,
-- .so link, pkg-config file, GIR and vapi) and docs (Arch's gspell-docs).

metadata({
	name = "gspell",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Spell-checking library for GTK applications",
	website = "https://gitlab.gnome.org/GNOME/gspell",
	git = "https://gitlab.gnome.org/GNOME/gspell",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Sébastien Wilmet and the gspell contributors",
		website = "https://gitlab.gnome.org/GNOME/gspell",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "gspell-app1" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libgspell-1.so" },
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
			libs = { "libgspell-1.so.3" },
			hints = { dnf = "gspell", pacman = "gspell", apt = "libgspell-1-3" },
		},
	},
	tags = { "c", "library", "gtk", "spelling" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/gspell/" .. series .. "/gspell-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/gspell/" .. series .. "/gspell-" .. version .. ".tar.xz",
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
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/gtk-doc",
					"zoi:@core/icu",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/vala",
					"zoi:@main/enchant:dev",
					"zoi:@main/gnome/gtk3:dev",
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
					"zoi:@core/icu",
					"zoi:@main/enchant",
					"zoi:@main/gnome/gtk3",
					"zoi:@main/pango",
				},
			},
			dev = {
				required = {
					"zoi:@main/enchant:dev",
					"zoi:@main/gnome/gspell",
					"zoi:@main/gnome/gtk3:dev",
				},
			},
			docs = {},
		},
	},
	test = {
		required = {
			-- upstream's tests (Arch Linux's checkdepends): the Hunspell
			-- provider, its American English dictionary and a display
			"zoi:@main/enchant:hunspell",
			"zoi:@main/hunspell-en",
			"zoi:@main/xorg/xvfb",
		},
	},
})

local src = "gspell-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libgspell-1.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
	"usr/share/vala",
}
local doc_files = { "usr/share/gtk-doc" }

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Dgtk_doc=true", "-Dinstall_tests=false" })
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.remove(dev_files)
		files.remove(doc_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "docs" then
		files.keep(doc_files)
	end

	zlicense(src .. "/LICENSES/LGPL-2.1-or-later.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests with Enchant ordered to Hunspell (Arch Linux's
		-- check()), then the staged library checks and suggests words in
		-- American English.
		main = [[
			echo '*:hunspell' > enchant.ordering
			ENCHANT_CONFIG_DIR="$PWD" xvfb-run -a -s '-nolisten local' \
				meson test -C build --print-errorlogs
			test -e "$ROOT/usr/lib/libgspell-1.so.3"
			test -s "$ROOT/usr/lib/girepository-1.0/Gspell-1.typelib"
			cat > gspell-test.c <<'EOF'
#include <gspell/gspell.h>
int main(void) {
	const GspellLanguage *en = gspell_language_lookup("en_US");
	if (en == NULL) return 1;
	GspellChecker *c = gspell_checker_new(en);
	GError *err = NULL;
	if (!gspell_checker_check_word(c, "hello", -1, &err)) return 2;
	if (gspell_checker_check_word(c, "helo", -1, &err)) return 3;
	GSList *s = gspell_checker_get_suggestions(c, "helo", -1);
	if (s == NULL) return 4;
	g_slist_free_full(s, g_free);
	g_object_unref(c);
	return 0;
}
EOF
			cc -o gspell-test gspell-test.c -I"$SRC" -Ibuild -L"$ROOT/usr/lib" -l:libgspell-1.so.3 \
				$(pkg-config --cflags --libs gtk+-3.0 enchant-2)
			ENCHANT_CONFIG_DIR="$PWD" LD_LIBRARY_PATH="$ROOT/usr/lib" ./gspell-test
		]],
		dev = [[
			test -f "$ROOT/usr/include/gspell-1/gspell/gspell.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion gspell-1)" = "$VER"
			test -s "$ROOT/usr/share/gir-1.0/Gspell-1.gir"
			test -f "$ROOT/usr/share/vala/vapi/gspell-1.vapi"
		]],
		docs = [[ls "$ROOT"/usr/share/gtk-doc/html/gspell-1*/index.html >/dev/null]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
