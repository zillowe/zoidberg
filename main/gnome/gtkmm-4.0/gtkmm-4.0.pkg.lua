local version = ZOI.VERSION or "4.24.0"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash is GNOME's own checksum file
-- (gtkmm-4.24.0.sha256sum on download.gnome.org). GNOME publishes no
-- signature for it (Arch Linux builds the git tag, unsigned).
local sha256 = "7fd9cea356e7d3b74bf7d2a51d7e0e6763f3f9f1cddc5e77c8b0b5b7fa9d5e5a"
local series = version:match("^(%d+%.%d+)")

-- C++ bindings for GTK 4 (gtkmm with gdkmm, API 4.0), built as Arch
-- Linux's gtkmm-4.0: upstream's tests run on an Xvfb display, as Arch's
-- check(); the demo is not installed by Arch either, so it is off. test()
-- also builds a widget tree with the staged library on GTK's Broadway
-- backend.
-- Built with the Doxygen API reference, as Arch Linux's gtkmm-4.0-docs
-- (HTML and a Devhelp book, in the docs sub-package); its class diagrams
-- are drawn with Graphviz, and the references of the modules it uses are
-- linked through their tag files.
-- The release tarball carries the generated sources, so Arch Linux's
-- maintainer mode (regenerating them with mm-common's gmmproc) is not
-- needed.
-- Split into main (the library), dev (headers, the configuration header
-- directory under /usr/lib, .so link and pkg-config files) and docs.

metadata({
	name = "gtkmm-4.0",
	repo = "main/gnome",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "C++ bindings for GTK 4",
	website = "https://www.gtkmm.org/",
	git = "https://gitlab.gnome.org/GNOME/gtkmm",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Murray Cumming, Kjell Ahlstedt and the gtkmm contributors",
		website = "https://gitlab.gnome.org/GNOME/gtkmm",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libgtkmm-4.0.so" },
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
			libs = { "libgtkmm-4.0.so.0" },
			hints = { dnf = "gtkmm4.0", pacman = "gtkmm-4.0", apt = "libgtkmm-4.0-0" },
		},
	},
	tags = { "c++", "library", "gui", "gtk", "gnome" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/gtkmm/" .. series .. "/gtkmm-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/gtkmm/" .. series .. "/gtkmm-" .. version .. ".tar.xz",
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
					"zoi:@main/gdk-pixbuf2:dev",
					"zoi:@main/gnome/cairomm-1.16:dev",
					"zoi:@main/gnome/cairomm-1.16:docs",
					"zoi:@main/gnome/glibmm-2.68:dev",
					"zoi:@main/gnome/glibmm-2.68:docs",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gnome/libsigc-3.0:dev",
					"zoi:@main/gnome/libsigc-3.0:docs",
					"zoi:@main/gnome/mm-common",
					"zoi:@main/gnome/pangomm-2.48:dev",
					"zoi:@main/gnome/pangomm-2.48:docs",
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
					"zoi:@core/vulkan-icd-loader",
					"zoi:@main/cairo",
					"zoi:@main/gdk-pixbuf2",
					"zoi:@main/gnome/cairomm-1.16",
					"zoi:@main/gnome/glibmm-2.68",
					"zoi:@main/gnome/gtk4",
					"zoi:@main/gnome/libsigc-3.0",
					"zoi:@main/gnome/pangomm-2.48",
					"zoi:@main/graphene",
				},
			},
			dev = {
				required = {
					"zoi:@main/gnome/glibmm-2.68:dev",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gnome/gtkmm-4.0",
					"zoi:@main/gnome/pangomm-2.48:dev",
				},
			},
			docs = {},
		},
	},
	test = {
		required = {
			"zoi:@main/gnome/gtk4",
			-- upstream's tests' display (Arch Linux's checkdepends)
			"zoi:@main/xorg/xvfb",
		},
	},
})

local src = "gtkmm-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/gtkmm-4.0",
	"usr/lib/libgtkmm-4.0.so",
	"usr/lib/pkgconfig",
}
local doc_files = { "usr/share/devhelp", "usr/share/doc" }

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Dbuild-documentation=true", "-Dbuild-demos=false", "-Dbuild-tests=true" })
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
		-- Upstream's tests (Arch Linux's check()); then a Gtk::Application
		-- shows a window with a label and a button on a Broadway display
		-- served by gtk4-broadwayd.
		main = [[
			xvfb-run -a -s '-nolisten local' meson test -C build --print-errorlogs
			test -e "$ROOT/usr/lib/libgtkmm-4.0.so.0"
			cat > gtkmm-test.cc <<'EOF'
#include <gtkmm.h>
class Win : public Gtk::Window {
public:
	Win() : box(Gtk::Orientation::VERTICAL), label("Zoi"), button("OK") {
		box.append(label);
		box.append(button);
		set_child(box);
	}
	Gtk::Box box;
	Gtk::Label label;
	Gtk::Button button;
};
int main(int argc, char **argv) {
	auto app = Gtk::Application::create("org.example.ZoiTest", Gio::Application::Flags::NON_UNIQUE);
	int status = 10;
	app->signal_activate().connect([&] {
		auto *w = new Win();
		app->add_window(*w);
		w->present();
		Glib::signal_timeout().connect_once([&, w] {
			status = (w->label.get_mapped() && w->label.get_text() == "Zoi") ? 0 : 11;
			w->hide();
			app->quit();
		}, 300);
	});
	int r = app->run(argc, argv);
	return r != 0 ? r : status;
}
EOF
			# untracked: the headers the release tarball brings generated.
			c++ -std=c++17 -o gtkmm-test gtkmm-test.cc -I"$SRC" -I"$SRC/gtk" -I"$SRC/gdk" -I"$SRC/gsk" \
				-I"$SRC/untracked/gtk" -I"$SRC/untracked/gdk" -I"$SRC/untracked/gsk" -Ibuild -Ibuild/gtk -Ibuild/gdk -Ibuild/gsk \
				-L"$ROOT/usr/lib" -l:libgtkmm-4.0.so.0 $(pkg-config --cflags --libs gtk4 pangomm-2.48 cairomm-1.16 giomm-2.68)
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			export XDG_RUNTIME_DIR="$PWD/broadway-run"
			mkdir -p -m 700 "$XDG_RUNTIME_DIR"
			gtk4-broadwayd :10 & bpid=$!
			trap 'kill $bpid 2>/dev/null' EXIT
			sleep 1
			GDK_BACKEND=broadway BROADWAY_DISPLAY=:10 ./gtkmm-test
		]],
		dev = [[
			test -f "$ROOT/usr/include/gtkmm-4.0/gtkmm.h"
			test -f "$ROOT/usr/lib/gtkmm-4.0/include/gtkmmconfig.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion gtkmm-4.0)" = "$VER"
		]],
		-- The API reference, with Graphviz's inheritance diagrams.
		docs = [[
			d="$ROOT/usr/share/doc/gtkmm-4.0"
			test -s "$d/reference/html/index.html"
			test -s "$d/reference/gtkmm-4.0.tag"
			ls "$d"/reference/html/*__inherit__graph* >/dev/null
			test -s "$ROOT/usr/share/devhelp/books/gtkmm-4.0/gtkmm-4.0.devhelp2"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
