local version = ZOI.VERSION or "2.58.0"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file (sha512),
-- and its sha256 GNOME's own checksum file. GNOME publishes no signature
-- for it (Arch Linux builds the git tag, unsigned).
local sha512 =
	"54dc329bde2000aa70e2c18f56fbf3ceddb8b40aa4cf9ff278e28ad1030279c536a58faff2cc871ad1ea6030206c59c9babf79f27339b5f0d149f9e8da4cfda2"
local series = version:match("^(%d+%.%d+)")

-- C++ bindings for Pango (API 2.48), built as Arch Linux's pangomm-2.48;
-- upstream has no tests, so test() lays out text with the staged library.
-- Built with the Doxygen API reference, as Arch Linux's pangomm-2.48-docs
-- (HTML and a Devhelp book, in the docs sub-package); its class diagrams
-- are drawn with Graphviz, and the references of the modules it uses are
-- linked through their tag files.
-- The release tarball carries the generated sources, so Arch Linux's
-- maintainer mode (regenerating them with mm-common's gmmproc) is not
-- needed.
-- Split into main (the library), dev (headers, the configuration header
-- directory under /usr/lib, .so link and pkg-config files) and docs.

metadata({
	name = "pangomm-2.48",
	repo = "main/gnome",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "C++ bindings for Pango",
	website = "https://www.gtkmm.org/",
	git = "https://gitlab.gnome.org/GNOME/pangomm",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Murray Cumming, Kjell Ahlstedt and the pangomm contributors",
		website = "https://gitlab.gnome.org/GNOME/pangomm",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libpangomm-2.48.so" },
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
			libs = { "libpangomm-2.48.so.1" },
			hints = { dnf = "pangomm2.48", pacman = "pangomm-2.48", apt = "libpangomm-2.48-1t64" },
		},
	},
	tags = { "c++", "library", "text", "pango", "gnome" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/pangomm/" .. series .. "/pangomm-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/pangomm/" .. series .. "/pangomm-" .. version .. ".tar.xz",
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
					"zoi:@core/doxygen",
					"zoi:@core/gcc",
					"zoi:@core/glib2:devel",
					"zoi:@core/libxslt",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@main/gnome/cairomm-1.16:dev",
					"zoi:@main/gnome/cairomm-1.16:docs",
					"zoi:@main/gnome/glibmm-2.68:dev",
					"zoi:@main/gnome/glibmm-2.68:docs",
					"zoi:@main/gnome/libsigc-3.0:dev",
					"zoi:@main/gnome/libsigc-3.0:docs",
					"zoi:@main/gnome/mm-common",
					"zoi:@main/graphviz",
					"zoi:@main/pango:dev",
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
					"zoi:@main/gnome/cairomm-1.16",
					"zoi:@main/gnome/glibmm-2.68",
					"zoi:@main/gnome/libsigc-3.0",
					"zoi:@main/pango",
				},
			},
			dev = {
				required = {
					"zoi:@main/gnome/cairomm-1.16:dev",
					"zoi:@main/gnome/glibmm-2.68:dev",
					"zoi:@main/gnome/pangomm-2.48",
					"zoi:@main/pango:dev",
				},
			},
			docs = {},
		},
	},
})

local src = "pangomm-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libpangomm-2.48.so",
	"usr/lib/pangomm-2.48",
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
		-- The staged library lays out a line of text on a cairo surface.
		main = [[
			test -e "$ROOT/usr/lib/libpangomm-2.48.so.1"
			cat > pangomm-test.cc <<'EOF'
#include <pangomm.h>
#include <pangomm/init.h>
int main() {
	Pango::init();
	auto s = Cairo::ImageSurface::create(Cairo::Surface::Format::ARGB32, 200, 50);
	auto cr = Cairo::Context::create(s);
	auto layout = Pango::Layout::create(cr);
	layout->set_text("Zoi");
	int w = 0, h = 0;
	layout->get_pixel_size(w, h);
	return (layout->get_text() == "Zoi" && h > 0) ? 0 : 1;
}
EOF
			# untracked: the headers the release tarball brings generated.
			c++ -std=c++17 -o pangomm-test pangomm-test.cc -I"$SRC" -I"$SRC/pango" \
				-I"$SRC/untracked/pango" -Ibuild -Ibuild/pango \
				-L"$ROOT/usr/lib" -l:libpangomm-2.48.so.1 $(pkg-config --cflags --libs cairomm-1.16 glibmm-2.68 pangocairo)
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./pangomm-test
		]],
		dev = [[
			test -f "$ROOT/usr/include/pangomm-2.48/pangomm.h"
			test -f "$ROOT/usr/lib/pangomm-2.48/include/pangommconfig.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion pangomm-2.48)" = "$VER"
		]],
		-- The API reference, with Graphviz's inheritance diagrams.
		docs = [[
			d="$ROOT/usr/share/doc/pangomm-2.48"
			test -s "$d/reference/html/index.html"
			test -s "$d/reference/pangomm-2.48.tag"
			ls "$d"/reference/html/*__inherit__graph* >/dev/null
			test -s "$ROOT/usr/share/devhelp/books/pangomm-2.48/pangomm-2.48.devhelp2"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
