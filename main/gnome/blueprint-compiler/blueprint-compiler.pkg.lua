local version = ZOI.VERSION or "0.22.2"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file
-- (sha512). GNOME publishes no signature for it (Arch Linux builds the git
-- tag, unsigned).
local sha512 = "bdc380a3d77b33a71139ee4f0da97effa5c95876251563a904e25762f93b592393fdb9a6c99b294aea8a9a93ba411d17491da95427020860dfd8a696402c0b80"
local series = version:match("^(%d+%.%d+)")

-- A markup language for GTK 4 user interfaces and its compiler to GtkBuilder
-- XML (GNOME Settings and many GNOME applications build their interfaces
-- with it), as Arch Linux builds it: the blueprint-compiler program and its
-- Python package (type information from GObject introspection), and its
-- HTML documentation (Sphinx with the Furo theme) in
-- /usr/share/doc/blueprint-compiler/en.
-- Upstream's tests instantiate GTK 4 and libadwaita widgets under Xvfb, as
-- Arch Linux's check(); test() also compiles a blueprint with the staged
-- compiler.

metadata({
	name = "blueprint-compiler",
	repo = "main/gnome",
	version = version,
	revision = "3",
	description = "Markup language and compiler for GTK 4 user interfaces",
	website = "https://gnome.pages.gitlab.gnome.org/blueprint-compiler/",
	git = "https://gitlab.gnome.org/GNOME/blueprint-compiler",
	license = "LGPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "James Westman and the Blueprint contributors",
		website = "https://gitlab.gnome.org/GNOME/blueprint-compiler",
	},
	bins = { "blueprint-compiler" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "blueprint-compiler" },
		hints = { dnf = "blueprint-compiler", pacman = "blueprint-compiler", apt = "blueprint-compiler" },
	},
	tags = { "python", "gtk4", "compiler", "gnome", "development" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/blueprint-compiler/"
					.. series
					.. "/blueprint-compiler-"
					.. version
					.. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/blueprint-compiler/"
					.. series
					.. "/blueprint-compiler-"
					.. version
					.. ".tar.xz",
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
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/python",
					-- the documentation
					"zoi:@core/python/sphinx",
					"zoi:@main/python/furo",
				},
			},
		},
	},
	test = {
		required = {
			-- The Gtk-4.0 typelib the test blueprint is checked against,
			-- and what upstream's tests instantiate (Arch Linux's
			-- checkdepends): libadwaita's widgets on an Xvfb display, on a
			-- session bus.
			"zoi:@core/dbus",
			"zoi:@main/gnome/gtk4",
			"zoi:@main/gnome/libadwaita",
			-- the compiler reads typelibs with it
			"zoi:@main/python/pygobject",
			"zoi:@main/xorg/xvfb",
		},
	},
	runtime = {
		required = {
			"zoi:@core/glib2",
			"zoi:@core/gobject-introspection:runtime",
			"zoi:@core/python",
			"zoi:@main/python/pygobject",
		},
	},
})

local src = "blueprint-compiler-" .. version

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Ddocs=true" })
		meson.compile("build")
		-- The documentation is a target of its own, as Arch Linux builds it.
		sh.run([[meson compile -C build docs]])
	end)
end

function package()
	meson.install("build")
	sh.run([[
		docdir="$ROOT/usr/share/doc/blueprint-compiler"
		mkdir -p "$docdir"
		cp -a build/docs/en -t "$docdir"
		rm -r "$docdir/en/.doctrees"
	]])
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests, as Arch Linux's check().
	sh.run([[
		dbus-run-session xvfb-run -a -s '-screen 0 1920x1080x24 -nolisten local' \
			meson test -C build --print-errorlogs --no-rebuild
	]])
	-- The staged compiler turns a blueprint into GtkBuilder XML.
	sh.run([=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		w="$(mktemp -d "$PWD/blp-test.XXXXXX")"
		cat > "$w/t.blp" <<'EOF'
using Gtk 4.0;

Box box {
  orientation: vertical;
  Label {
    label: "Zoi";
  }
}
EOF
		PYTHONPATH="$site" "$ROOT/usr/bin/blueprint-compiler" compile --output "$w/t.ui" "$w/t.blp"
		grep -q '<object class="GtkBox" id="box">' "$w/t.ui"
		grep -q 'Zoi' "$w/t.ui"
		PYTHONPATH="$site" "$ROOT/usr/bin/blueprint-compiler" --version | grep -qF "$VER"
		grep -q 'furo' "$ROOT/usr/share/doc/blueprint-compiler/en/index.html"
		rm -rf "$w"
	]=], { VER = version })
	return true
end
