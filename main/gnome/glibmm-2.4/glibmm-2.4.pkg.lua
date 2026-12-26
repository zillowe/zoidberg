local version = ZOI.VERSION or "2.66.10"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash is GNOME's own checksum file
-- (glibmm-2.66.10.sha256sum on download.gnome.org). GNOME publishes no
-- signature for it (Arch Linux builds the git tag, unsigned).
local sha256 = "2b61780203aed98e701d3ea57c8f353e7c8ada9706a79be782f6c5153dd035c0"
local series = version:match("^(%d+%.%d+)")

-- C++ bindings for GLib and GIO (glibmm and giomm, API 2.4: the stable
-- series 2.66 of the GTK 3 generation, on libsigc++ 2, which gtkmm-3.0 and
-- Inkscape use), built as Arch Linux's glibmm, with gmmproc (the binding generator other mm
-- modules build with) in the dev sub-package; upstream's tests run in
-- test() as Arch runs them.
-- Built with the Doxygen API reference, as Arch Linux's glibmm-docs
-- (HTML and a Devhelp book, in the docs sub-package); its class diagrams
-- are drawn with Graphviz, and the references of the modules it uses are
-- linked through their tag files.
-- The release tarball carries the generated sources, so Arch Linux's
-- maintainer mode (regenerating them with mm-common's gmmproc) is not
-- needed.
-- Split into main (the libraries), dev (headers, the configuration header
-- directory under /usr/lib, .so link, gmmproc and its m4 files and
-- pkg-config files) and docs.

metadata({
	name = "glibmm-2.4",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "C++ bindings for GLib",
	website = "https://www.gtkmm.org/",
	git = "https://gitlab.gnome.org/GNOME/glibmm",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Murray Cumming, Kjell Ahlstedt and the glibmm contributors",
		website = "https://gitlab.gnome.org/GNOME/glibmm",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libglibmm-2.4.so", "libgiomm-2.4.so" },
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
			libs = { "libglibmm-2.4.so.1", "libgiomm-2.4.so.1" },
			hints = { dnf = "glibmm24", pacman = "glibmm", apt = "libglibmm-2.4-1t64" },
		},
	},
	tags = { "c++", "library", "glib", "gnome" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/glibmm/" .. series .. "/glibmm-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/glibmm/" .. series .. "/glibmm-" .. version .. ".tar.xz",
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
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/libxslt",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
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
					"zoi:@main/gnome/libsigc-2.0",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					-- gmmproc runs m4 and perl
					"zoi:@core/m4",
					"zoi:@core/perl",
					"zoi:@main/gnome/glibmm-2.4",
					"zoi:@main/gnome/libsigc-2.0:dev",
				},
			},
			docs = {},
		},
	},
	test = {
		required = {
			"zoi:@main/glib-networking",
		},
	},
})

local src = "glibmm-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/giomm-2.4",
	"usr/lib/glibmm-2.4",
	"usr/lib/libgiomm-2.4.so",
	"usr/lib/libglibmm-2.4.so",
	"usr/lib/pkgconfig",
}
local doc_files = { "usr/share/devhelp", "usr/share/doc" }

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Dbuild-documentation=true", "-Dbuild-examples=false" })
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
		-- The tarball's templates are not executable (as Fedora).
		sh.run([[chmod 755 "$ROOT/usr/lib/glibmm-2.4/proc/gmmproc" "$ROOT/usr/lib/glibmm-2.4/proc/generate_wrap_init.pl"]])
	elseif sub == "docs" then
		files.keep(doc_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests, as Arch Linux runs them, then the staged libraries
		-- run a main loop and read a file through giomm.
		main = [[
			meson test -C build --print-errorlogs
			test -e "$ROOT/usr/lib/libglibmm-2.4.so.1"
			test -e "$ROOT/usr/lib/libgiomm-2.4.so.1"
			cat > glibmm-test.cc <<'EOF'
#include <giomm.h>
#include <glibmm.h>
int main() {
	Gio::init();
	auto loop = Glib::MainLoop::create();
	bool fired = false;
	Glib::signal_timeout().connect_once([&] { fired = true; loop->quit(); }, 10);
	loop->run();
	Glib::file_set_contents("zoi.txt", "zoi");
	auto f = Gio::File::create_for_path("zoi.txt");
	char *data = nullptr;
	gsize len = 0;
	f->load_contents(data, len);
	bool ok = fired && std::string(data, len) == "zoi";
	g_free(data);
	return ok ? 0 : 1;
}
EOF
			# untracked: the headers the release tarball brings generated.
			c++ -std=c++17 -o glibmm-test glibmm-test.cc -I"$SRC/glib" -I"$SRC/gio" \
				-I"$SRC/untracked/glib" -I"$SRC/untracked/gio" -Ibuild/glib -Ibuild/gio \
				-L"$ROOT/usr/lib" -l:libgiomm-2.4.so.1 -l:libglibmm-2.4.so.1 $(pkg-config --cflags --libs sigc++-2.0 gio-2.0)
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./glibmm-test
		]],
		dev = [[
			test -f "$ROOT/usr/include/glibmm-2.4/glibmm.h"
			test -f "$ROOT/usr/include/giomm-2.4/giomm.h"
			test -x "$ROOT/usr/lib/glibmm-2.4/proc/gmmproc"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion glibmm-2.4)" = "$VER"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion giomm-2.4)" = "$VER"
		]],
		-- The API reference, with Graphviz's inheritance diagrams.
		docs = [[
			d="$ROOT/usr/share/doc/glibmm-2.4"
			test -s "$d/reference/html/index.html"
			test -s "$d/reference/glibmm-2.4.tag"
			ls "$d"/reference/html/*__inherit__graph* >/dev/null
			test -s "$ROOT/usr/share/devhelp/books/glibmm-2.4/glibmm-2.4.devhelp2"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
