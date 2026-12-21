local version = ZOI.VERSION or "0.10.2"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash is GNOME's own checksum file
-- (librest-0.10.2.sha256sum on download.gnome.org). GNOME publishes no
-- signature for it (Arch Linux builds the git tag, unsigned).
local sha256 = "7b6cb912bb3a22cfa7dcf005925dcb62883024db0c09099486e7d6851185c9b8"
local series = version:match("^(%d+%.%d+)")

-- A library for RESTful web services with OAuth 2 (GNOME Online Accounts'
-- providers), built as Arch Linux's librest pkgbase: libsoup 3, JSON and
-- XML parsing (rest-extras), introspection data, the Vala API, the API
-- reference (gi-docgen) and the GTK 4 demo; upstream's tests (without the
-- rest-extras suite, which needs network access) run in test() as Arch
-- runs them.
-- Split as Arch Linux, with the development files apart:
--   main:  librest-1.0, librest-extras-1.0 and their typelibs
--   dev:   headers, .so links, pkg-config files, GIRs and vapis
--   demos: librest-demo (Arch's librest-demos)
--   docs:  the API reference (Arch's librest-docs)

metadata({
	name = "librest",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library for accessing RESTful web services",
	website = "https://gitlab.gnome.org/GNOME/librest",
	git = "https://gitlab.gnome.org/GNOME/librest",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Rob Bradford, Günther Wagner and the librest contributors",
		website = "https://gitlab.gnome.org/GNOME/librest",
	},
	sub_packages = { "main", "dev", "demos", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		demos = { "librest-demo" },
		docs = {},
	},
	sub_provides = {
		main = { "librest-1.0.so", "librest-extras-1.0.so" },
		dev = {},
		demos = {},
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
			libs = { "librest-1.0.so.0" },
			hints = { dnf = "librest", pacman = "librest", apt = "librest-1.0-0" },
		},
	},
	tags = { "c", "library", "web", "oauth", "gnome" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/librest/" .. series .. "/librest-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/librest/" .. series .. "/librest-" .. version .. ".tar.xz",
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
					"zoi:@core/gi-docgen",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/json-glib:dev",
					"zoi:@core/libxml2",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/vala",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gnome/gtksourceview5:dev",
					"zoi:@main/gnome/libadwaita:dev",
					"zoi:@main/libsoup3:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/json-glib",
					"zoi:@core/libxml2",
					"zoi:@main/libsoup3",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@core/json-glib:dev",
					"zoi:@main/gnome/librest",
					"zoi:@main/libsoup3:dev",
				},
			},
			demos = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/json-glib",
					"zoi:@main/gnome/gtk4",
					"zoi:@main/gnome/gtksourceview5",
					"zoi:@main/gnome/libadwaita",
					"zoi:@main/gnome/librest",
					"zoi:@main/libsoup3",
				},
			},
			docs = {},
		},
	},
})

local src = "librest-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/librest-1.0.so",
	"usr/lib/librest-extras-1.0.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
	"usr/share/vala",
}
local demos_files = {
	"usr/bin/librest-demo",
	"usr/share/applications/org.gnome.RestDemo.desktop",
}

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Dvapi=true", "-Dgtk_doc=true", "-Dexamples=true", "-Dtests=true" })
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.remove(dev_files)
		files.remove(demos_files)
		files.remove({ "usr/share/doc" })
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "demos" then
		files.keep(demos_files)
	elseif sub == "docs" then
		files.keep({ "usr/share/doc" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (against a local HTTP server), as Arch Linux
		-- runs them, then the staged libraries and typelibs.
		main = [[
			meson test -C build --print-errorlogs --no-suite rest-extras
			test -e "$ROOT/usr/lib/librest-1.0.so.0"
			test -e "$ROOT/usr/lib/librest-extras-1.0.so.0"
			test -s "$ROOT/usr/lib/girepository-1.0/Rest-1.0.typelib"
		]],
		dev = [[
			test -f "$ROOT/usr/include/rest-1.0/rest/rest-proxy.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion rest-1.0)" = "$VER"
			test -s "$ROOT/usr/share/gir-1.0/Rest-1.0.gir"
		]],
		demos = [[test -x "$ROOT/usr/bin/librest-demo"]],
		docs = [[ls "$ROOT"/usr/share/doc/*/index.html >/dev/null]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
