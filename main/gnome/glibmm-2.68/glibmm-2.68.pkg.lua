local version = ZOI.VERSION or "2.90.0"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file (sha512),
-- and its sha256 GNOME's own checksum file. GNOME publishes no signature
-- for it (Arch Linux builds the git tag, unsigned).
local sha512 =
	"ac5972b9f42972aac36064a2aa2d9fd085b25836d91b3c8b06bc0fb6f6d600366d0e2d24be7d8e88fd7984c6d51b5ae4546463b502d0b73676de50931ad065f9"
local series = version:match("^(%d+%.%d+)")

-- C++ bindings for GLib and GIO (glibmm and giomm, API 2.68), built as
-- Arch Linux's glibmm-2.68, with gmmproc (the binding generator other mm
-- modules build with) in the dev sub-package; upstream's tests run in
-- test() as Arch runs them.
-- Built with the Doxygen API reference, as Arch Linux's glibmm-2.68-docs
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
	name = "glibmm-2.68",
	repo = "main/gnome",
	version = version,
	revision = "2",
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
		main = { "libglibmm-2.68.so", "libgiomm-2.68.so" },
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
			libs = { "libglibmm-2.68.so.1", "libgiomm-2.68.so.1" },
			hints = { dnf = "glibmm2.68", pacman = "glibmm-2.68", apt = "libglibmm-2.68-1t64" },
		},
	},
	tags = { "c++", "library", "glib", "gnome" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/glibmm/" .. series .. "/glibmm-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/glibmm/" .. series .. "/glibmm-" .. version .. ".tar.xz",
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
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/libxslt",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@main/gnome/libsigc-3.0:dev",
					"zoi:@main/gnome/libsigc-3.0:docs",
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
					"zoi:@main/gnome/libsigc-3.0",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					-- gmmproc runs m4 and perl
					"zoi:@core/m4",
					"zoi:@core/perl",
					"zoi:@main/gnome/glibmm-2.68",
					"zoi:@main/gnome/libsigc-3.0:dev",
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
	"usr/lib/giomm-2.68",
	"usr/lib/glibmm-2.68",
	"usr/lib/libgiomm-2.68.so",
	"usr/lib/libglibmm-2.68.so",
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
		sh.run([[chmod 755 "$ROOT/usr/lib/glibmm-2.68/proc/gmmproc" "$ROOT/usr/lib/glibmm-2.68/proc/generate_wrap_init.pl"]])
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
			test -e "$ROOT/usr/lib/libglibmm-2.68.so.1"
			test -e "$ROOT/usr/lib/libgiomm-2.68.so.1"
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
				-L"$ROOT/usr/lib" -l:libgiomm-2.68.so.1 -l:libglibmm-2.68.so.1 $(pkg-config --cflags --libs sigc++-3.0 gio-2.0)
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./glibmm-test
		]],
		dev = [[
			test -f "$ROOT/usr/include/glibmm-2.68/glibmm.h"
			test -f "$ROOT/usr/include/giomm-2.68/giomm.h"
			test -x "$ROOT/usr/lib/glibmm-2.68/proc/gmmproc"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion glibmm-2.68)" = "$VER"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion giomm-2.68)" = "$VER"
		]],
		-- The API reference, with Graphviz's inheritance diagrams.
		docs = [[
			d="$ROOT/usr/share/doc/glibmm-2.68"
			test -s "$d/reference/html/index.html"
			test -s "$d/reference/glibmm-2.68.tag"
			ls "$d"/reference/html/*__inherit__graph* >/dev/null
			test -s "$ROOT/usr/share/devhelp/books/glibmm-2.68/glibmm-2.68.devhelp2"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
