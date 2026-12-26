local version = ZOI.VERSION or "2.28.5"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash is GNOME's own checksum file
-- (atkmm-2.28.5.sha256sum on download.gnome.org). GNOME publishes no
-- signature for it (Arch Linux builds the git tag, unsigned).
local sha256 = "ae449192a582a2582a95e0602b15d792bbd639e836339b81ef916aa87540ac5c"
local series = version:match("^(%d+%.%d+)")

-- C++ bindings for ATK, the accessibility toolkit GTK 3 implements (API
-- 1.6: the 2.28 series of the GTK 3 generation, on glibmm-2.4), built as
-- Arch Linux's atkmm; gtkmm-3.0 (@main/gnome/gtkmm-3.0) wraps its
-- accessibility objects with it. Upstream has no tests, so test() uses
-- the staged library's wrapped types.
-- Built with the Doxygen API reference, as Arch Linux's atkmm-docs
-- (HTML and a Devhelp book, in the docs sub-package); its class diagrams
-- are drawn with Graphviz, and the references of the modules it uses are
-- linked through their tag files.
-- The release tarball carries the generated sources, so Arch Linux's
-- maintainer mode (regenerating them with mm-common's gmmproc) is not
-- needed.
-- Split into main (the library), dev (headers, the configuration header
-- directory under /usr/lib, .so link and pkg-config files) and docs.

metadata({
	name = "atkmm-1.6",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "C++ bindings for ATK",
	website = "https://www.gtkmm.org/",
	git = "https://gitlab.gnome.org/GNOME/atkmm",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Murray Cumming, Kjell Ahlstedt and the atkmm contributors",
		website = "https://gitlab.gnome.org/GNOME/atkmm",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libatkmm-1.6.so" },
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
			libs = { "libatkmm-1.6.so.1" },
			hints = { dnf = "atkmm", pacman = "atkmm", apt = "libatkmm-1.6-1v5" },
		},
	},
	tags = { "c++", "library", "accessibility", "atk" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/atkmm/" .. series .. "/atkmm-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/atkmm/" .. series .. "/atkmm-" .. version .. ".tar.xz",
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
					"zoi:@core/doxygen",
					"zoi:@core/gcc",
					"zoi:@core/glib2:devel",
					"zoi:@core/libxslt",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@main/at-spi2-core:dev",
					"zoi:@main/gnome/glibmm-2.4:dev",
					"zoi:@main/gnome/glibmm-2.4:docs",
					"zoi:@main/gnome/libsigc-2.0:dev",
					"zoi:@main/gnome/libsigc-2.0:docs",
					"zoi:@main/gnome/mm-common",
					"zoi:@main/graphviz",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@main/at-spi2-core",
					"zoi:@main/gnome/glibmm-2.4",
					"zoi:@main/gnome/libsigc-2.0",
				},
			},
			dev = {
				required = {
					"zoi:@main/at-spi2-core:dev",
					"zoi:@main/gnome/atkmm-1.6",
					"zoi:@main/gnome/glibmm-2.4:dev",
				},
			},
			docs = {},
		},
	},
})

local src = "atkmm-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libatkmm-1.6.so",
	"usr/lib/atkmm-1.6",
	"usr/lib/pkgconfig",
}
local doc_files = { "usr/share/devhelp", "usr/share/doc" }

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Dbuild-documentation=true" })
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

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged library initializes and registers its wrapped types.
		main = [[
			test -e "$ROOT/usr/lib/libatkmm-1.6.so.1"
			cat > atkmm-test.cc <<'EOF'
#include <atkmm.h>
#include <atkmm/init.h>
int main() {
	Atk::init();
	GType t = Atk::Object::get_type();
	return (t != 0 && g_type_is_a(t, G_TYPE_OBJECT) && Atk::Component::get_type() != 0) ? 0 : 1;
}
EOF
			# untracked: the headers the release tarball brings generated.
			c++ -std=c++17 -o atkmm-test atkmm-test.cc -I"$SRC" -I"$SRC/atk" \
				-I"$SRC/untracked/atk" -Ibuild -Ibuild/atk \
				-L"$ROOT/usr/lib" -l:libatkmm-1.6.so.1 $(pkg-config --cflags --libs atk glibmm-2.4)
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./atkmm-test
		]],
		dev = [[
			test -f "$ROOT/usr/include/atkmm-1.6/atkmm.h"
			test -f "$ROOT/usr/lib/atkmm-1.6/include/atkmmconfig.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion atkmm-1.6)" = "$VER"
		]],
		-- The API reference, with Graphviz's inheritance diagrams.
		docs = [[
			d="$ROOT/usr/share/doc/atkmm-1.6"
			test -s "$d/reference/html/index.html"
			test -s "$d/reference/atkmm-1.6.tag"
			ls "$d"/reference/html/*__inherit__graph* >/dev/null
			test -s "$ROOT/usr/share/devhelp/books/atkmm-1.6/atkmm-1.6.devhelp2"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
