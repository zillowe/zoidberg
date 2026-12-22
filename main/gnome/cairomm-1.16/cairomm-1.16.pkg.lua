local version = ZOI.VERSION or "1.18.1"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (cairographics.org); the hash matches
-- Fedora's sources file (sha512), and its sha256 the checksum file upstream
-- publishes beside it. (Arch Linux builds the git tag, unsigned.)
local sha512 =
	"ff23565dba657b45658613971429b5f06a60c585b467e9a302bda8ded7cf33dc3d4290b1699bd2bde907f5cbd3c8b4219d4e7f8442d65f61712767db6cb21874"

-- C++ bindings for cairo (API 1.16), built as Arch Linux's cairomm-1.16.
-- Upstream's tests are built with Boost.Test (shared) and run, as Fedora
-- does (Arch Linux builds without them); test() also draws with the staged
-- library.
-- Built with the Doxygen API reference, as Arch Linux's cairomm-1.16-docs
-- (HTML and a Devhelp book, in the docs sub-package); its class diagrams
-- are drawn with Graphviz, and the references of the modules it uses are
-- linked through their tag files.
-- The release tarball carries the generated sources, so Arch Linux's
-- maintainer mode (regenerating them with mm-common's gmmproc) is not
-- needed.
-- Split into main (the library), dev (headers, the configuration header
-- directory under /usr/lib, .so link and pkg-config files) and docs.

metadata({
	name = "cairomm-1.16",
	repo = "main/gnome",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "C++ bindings for cairo",
	website = "https://www.cairographics.org/cairomm/",
	git = "https://gitlab.freedesktop.org/cairo/cairomm",
	license = "LGPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Murray Cumming, Kjell Ahlstedt and the cairomm contributors",
		website = "https://gitlab.freedesktop.org/cairo/cairomm",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libcairomm-1.16.so" },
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
			libs = { "libcairomm-1.16.so.1" },
			hints = { dnf = "cairomm1.16", pacman = "cairomm-1.16", apt = "libcairomm-1.16-1" },
		},
	},
	tags = { "c++", "library", "graphics", "cairo" },
	sources = {
		{
			url = "https://www.cairographics.org/releases/cairomm-" .. version .. ".tar.xz",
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
					"zoi:@core/libxslt",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@main/cairo:dev",
					"zoi:@main/gnome/libsigc-3.0:dev",
					"zoi:@main/gnome/libsigc-3.0:docs",
					"zoi:@main/gnome/mm-common",
					"zoi:@main/graphviz",
					-- upstream's tests (Boost.Test, Fontconfig and a font
					-- for the font face tests)
					"zoi:@core/fontconfig",
					"zoi:@main/boost",
					"zoi:@main/boost:dev",
					"zoi:@main/fonts/ttf-dejavu",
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
					"zoi:@core/glibc",
					"zoi:@main/cairo",
					"zoi:@main/gnome/libsigc-3.0",
				},
			},
			dev = {
				required = {
					"zoi:@main/cairo:dev",
					"zoi:@main/gnome/cairomm-1.16",
					"zoi:@main/gnome/libsigc-3.0:dev",
				},
			},
			docs = {},
		},
	},
})

local src = "cairomm-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cairomm-1.16",
	"usr/lib/libcairomm-1.16.so",
	"usr/lib/pkgconfig",
}
local doc_files = { "usr/share/devhelp", "usr/share/doc" }

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dbuild-documentation=true",
			"-Dbuild-examples=false",
			"-Dbuild-tests=true",
			"-Dboost-shared=true",
		})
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
		-- Upstream's tests, then the staged library paints an image surface
		-- and writes a PNG.
		main = [[
			meson test -C build --print-errorlogs
			test -e "$ROOT/usr/lib/libcairomm-1.16.so.1"
			cat > cairomm-test.cc <<'EOF'
#include <cairomm/cairomm.h>
int main() {
	auto s = Cairo::ImageSurface::create(Cairo::Surface::Format::ARGB32, 8, 8);
	auto cr = Cairo::Context::create(s);
	cr->set_source_rgb(0, 0, 1);
	cr->paint();
	s->write_to_png("cairomm.png");
	return s->get_data()[0] == 255 ? 0 : 1;
}
EOF
			c++ -std=c++17 -o cairomm-test cairomm-test.cc -I"$SRC" -Ibuild -Ibuild/cairomm \
				-L"$ROOT/usr/lib" -l:libcairomm-1.16.so.1 $(pkg-config --cflags --libs cairo sigc++-3.0)
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./cairomm-test
			test -s cairomm.png
		]],
		dev = [[
			test -f "$ROOT/usr/include/cairomm-1.16/cairomm/cairomm.h"
			test -f "$ROOT/usr/lib/cairomm-1.16/include/cairommconfig.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion cairomm-1.16)" = "$VER"
		]],
		-- The API reference, with Graphviz's inheritance diagrams.
		docs = [[
			d="$ROOT/usr/share/doc/cairomm-1.16"
			test -s "$d/reference/html/index.html"
			test -s "$d/reference/cairomm-1.16.tag"
			ls "$d"/reference/html/*__inherit__graph* >/dev/null
			test -s "$ROOT/usr/share/devhelp/books/cairomm-1.16/cairomm-1.16.devhelp2"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
