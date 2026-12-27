local version = ZOI.VERSION or "51.1"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file (sha512),
-- and its sha256 GNOME's own checksum file. GNOME publishes no signature for
-- it (Arch Linux builds the git tag, unsigned).
local sha512 =
	"74b91b34c53a45d22087571607aee2356ad8b65cb1c5ed7294d29f5df7c18ff9d8cff9f68c85c75bb9cb575abaf5fd4d483bf4617247972a41aaf39b9a4972fd"
local series = version:match("^(%d+)")

-- GNOME Calculator, as Arch Linux builds gnome-calculator: the calculator
-- (GTK 4, libadwaita, GtkSourceView), gcalccmd, the GNOME Shell search
-- provider, currency conversion rates downloaded with libsoup, and the
-- libraries it is built on, libgcalc (arbitrary precision with GMP, MPFR and
-- MPC) and libgci (GTK widgets for it), with introspection data, Vala APIs
-- and their valadoc reference, and the user help.
-- Split into main (the programs, libraries and typelibs), dev (headers, .so
-- links, pkg-config files, GIRs and vapis) and docs (the Devhelp books).

local sources = {
	{
		url = {
			"https://download.gnome.org/sources/gnome-calculator/" .. series .. "/gnome-calculator-" .. version .. ".tar.xz",
			"https://ftp.gnome.org/pub/GNOME/sources/gnome-calculator/" .. series .. "/gnome-calculator-" .. version .. ".tar.xz",
		},
		sha512 = sha512,
	},
}

metadata({
	name = "gnome-calculator",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "GNOME Scientific calculator",
	website = "https://apps.gnome.org/Calculator/",
	git = "https://gitlab.gnome.org/GNOME/gnome-calculator",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The GNOME Calculator contributors",
		website = "https://gitlab.gnome.org/GNOME/gnome-calculator",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "gnome-calculator", "gcalccmd" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libgcalc-2.so", "libgci-1.so" },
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
			hints = { dnf = "gnome-calculator", pacman = "gnome-calculator", apt = "gnome-calculator" },
		},
	},
	tags = { "vala", "gtk", "calculator", "math", "desktop", "gnome" },
	sources = sources,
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
					"zoi:@core/gmp",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/itstool",
					"zoi:@core/libmpc",
					"zoi:@core/libxml2",
					"zoi:@core/meson",
					"zoi:@core/mpfr",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/vala",
					"zoi:@core/vala:valadoc",
					"zoi:@main/appstream",
					"zoi:@main/desktop-file-utils",
					"zoi:@main/gnome/blueprint-compiler",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gnome/gtksourceview5:dev",
					"zoi:@main/gnome/libadwaita:dev",
					"zoi:@main/gnome/libgee:dev",
					"zoi:@main/libsoup3:dev",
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
					"zoi:@core/gmp",
					"zoi:@core/hicolor-icon-theme",
					"zoi:@core/libmpc",
					"zoi:@core/libxml2",
					"zoi:@core/mpfr",
					"zoi:@main/dconf",
					"zoi:@main/gnome/gtk4",
					"zoi:@main/gnome/gtksourceview5",
					"zoi:@main/gnome/libadwaita",
					"zoi:@main/gnome/libgee",
					"zoi:@main/libsoup3",
					"zoi:@main/pango",
				},
			},
			dev = {
				required = {
					"zoi:@main/gnome/gnome-calculator",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gnome/libgee:dev",
				},
			},
			docs = {},
		},
	},
})

local src = "gnome-calculator-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libgcalc-2.so",
	"usr/lib/libgci-1.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
	"usr/share/vala",
}
local docs_files = {
	"usr/share/devhelp",
}

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Ddoc=true", "-Dui-tests=false" })
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.remove(dev_files)
		files.remove(docs_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "docs" then
		files.keep(docs_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (as Arch Linux's check(): the equation, number,
		-- currency and serializer tests and the libgcalc tests; the UI tests
		-- need a display and are off, as in Arch Linux), then gcalccmd.
		main = [[
			meson test -C build --print-errorlogs
			bin="$ROOT/usr/bin/gnome-calculator"
			test -x "$bin"
			readelf -d "$bin" | grep -q 'libgtksourceview-5'
			readelf -d "$bin" | grep -q 'libmpfr'
			mkdir -p schemas
			glib-compile-schemas --targetdir=schemas "$ROOT/usr/share/glib-2.0/schemas"
			test "$(echo '2^10+sqrt(16)' | GSETTINGS_SCHEMA_DIR="$PWD/schemas" GSETTINGS_BACKEND=memory \
				LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/gcalccmd" | tr -d '> ')" = "1028"
			test -x "$ROOT/usr/lib/gnome-calculator-search-provider"
			test -f "$ROOT/usr/share/gnome-shell/search-providers/org.gnome.Calculator-search-provider.ini"
			ls "$ROOT"/usr/lib/libgcalc-2.so.* "$ROOT"/usr/lib/libgci-1.so.* >/dev/null
			test -s "$ROOT/usr/lib/girepository-1.0/GCalc-2.typelib"
			test -s "$ROOT/usr/lib/girepository-1.0/GCi-1.typelib"
			test -f "$ROOT/usr/share/applications/org.gnome.Calculator.desktop"
			test -f "$ROOT/usr/share/help/C/gnome-calculator/index.page"
		]],
		dev = [[
			test -f "$ROOT/usr/include/gcalc-2/gcalc/gcalc.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion gcalc-2)" = "$VER"
			test -s "$ROOT/usr/share/gir-1.0/GCalc-2.gir"
			test -f "$ROOT/usr/share/vala/vapi/gcalc-2.vapi"
			test -f "$ROOT/usr/share/vala/vapi/gci-1.vapi"
		]],
		docs = [[test -d "$ROOT/usr/share/devhelp/books/GCalc-2"]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
