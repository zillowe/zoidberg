local version = ZOI.VERSION or "2.12.1"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash is GNOME's own checksum file
-- (libsigc++-2.12.1.sha256sum on download.gnome.org). It is not signed
-- (Arch Linux builds the git tag).
local sha256 = "a9dbee323351d109b7aee074a9cb89ca3e7bcf8ad8edef1851f4cf359bd50843"
local series = version:match("^(%d+%.%d+)")

-- libsigc++ 2, the typesafe signal and callback framework of the C++
-- bindings of the GTK 3 generation (glibmm-2.4, gtkmm-3.0, used by
-- Inkscape), built as Arch Linux's libsigc++ (API 2.0; the recipe is named
-- libsigc-2.0, as @main/gnome/libsigc-3.0: Zoi names cannot hold '+');
-- upstream's tests run in test() as Arch runs them.
-- Built with the Doxygen API reference and the tutorial (DocBook, made
-- with xsltproc; not validated, as Arch Linux's build cannot fetch the
-- DocBook 5 schema either) as Arch Linux's libsigc++-docs
-- (HTML and a Devhelp book, in the docs sub-package); its class diagrams
-- are drawn with Graphviz, and the references of the modules it uses are
-- linked through their tag files.
-- The release tarball carries the generated sources, so Arch Linux's
-- maintainer mode (regenerating them with mm-common's gmmproc) is not
-- needed.
-- Split into main (the library), dev (headers, the configuration header
-- directory under /usr/lib, .so link and pkg-config files) and docs.

metadata({
	name = "libsigc-2.0",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Typesafe callback framework for C++",
	website = "https://libsigcplusplus.github.io/libsigcplusplus/",
	git = "https://github.com/libsigcplusplus/libsigcplusplus",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Murray Cumming, Kjell Ahlstedt and the libsigc++ contributors",
		website = "https://github.com/libsigcplusplus/libsigcplusplus",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libsigc-2.0.so" },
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
			libs = { "libsigc-2.0.so.0" },
			hints = { dnf = "libsigc++20", pacman = "libsigc++", apt = "libsigc++-2.0-0v5" },
		},
	},
	tags = { "c++", "library", "callbacks", "signals" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/libsigc++/" .. series .. "/libsigc++-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/libsigc++/" .. series .. "/libsigc++-" .. version .. ".tar.xz",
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
					"zoi:@core/docbook-xsl",
					"zoi:@core/doxygen",
					"zoi:@core/gcc",
					"zoi:@core/libxml2",
					"zoi:@core/libxslt",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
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
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@main/gnome/libsigc-2.0",
				},
			},
			docs = {},
		},
	},
})

local src = "libsigc++-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libsigc-2.0.so",
	"usr/lib/pkgconfig",
	"usr/lib/sigc++-2.0",
}
local doc_files = { "usr/share/devhelp", "usr/share/doc" }

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Dbuild-documentation=true", "-Dvalidation=false", "-Dbuild-examples=false", "-Dbuild-tests=true", "-Dbenchmark=false" })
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
		-- Upstream's tests, as Arch Linux runs them, then a signal connected
		-- to a lambda with the staged library.
		main = [[
			meson test -C build --print-errorlogs
			test -e "$ROOT/usr/lib/libsigc-2.0.so.0"
			cat > sigc-test.cc <<'EOF'
#include <sigc++/sigc++.h>
int main() {
	sigc::signal<int, int> s;
	int seen = 0;
	s.connect([&seen](int v) { seen = v; return v * 2; });
	return (s.emit(21) == 42 && seen == 21) ? 0 : 1;
}
EOF
			c++ -std=c++17 -o sigc-test sigc-test.cc -I"$SRC" -I"$SRC/untracked" -Ibuild \
				-L"$ROOT/usr/lib" -l:libsigc-2.0.so.0
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./sigc-test
		]],
		dev = [[
			test -f "$ROOT/usr/include/sigc++-2.0/sigc++/sigc++.h"
			test -f "$ROOT/usr/lib/sigc++-2.0/include/sigc++config.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion sigc++-2.0)" = "$VER"
		]],
		-- The API reference, with Graphviz's inheritance diagrams.
		docs = [[
			d="$ROOT/usr/share/doc/libsigc++-2.0"
			test -s "$d/reference/html/index.html"
			test -s "$d/reference/libsigc++-2.0.tag"
			ls "$d"/reference/html/*__inherit__graph* >/dev/null
			test -s "$ROOT/usr/share/devhelp/books/libsigc++-2.0/libsigc++-2.0.devhelp2"
			test -s "$d/tutorial/html/index.html"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
