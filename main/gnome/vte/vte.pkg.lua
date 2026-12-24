local version = ZOI.VERSION or "0.84.3"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash is GNOME's own checksum file
-- (vte-0.84.3.sha256sum on download.gnome.org). GNOME publishes no
-- signature for it (Arch Linux builds the git tag, unsigned).
local sha256 = "eb3cfccf16d394956ab3f339115aa20b0c736ffbd279daf980a660deb70f985d"
local series = version:match("^(%d+%.%d+)")

-- The terminal emulator widget for GTK 3 and GTK 4 (GNOME Console, Ptyxis,
-- gnome-terminal, Builder), built as Arch Linux's vte3 pkgbase: both GTK
-- versions, GnuTLS-encrypted scrollback, ICU and FriBidi, systemd scopes
-- for spawned shells, introspection data, the Vala API, the Glade catalog
-- and the API reference (gi-docgen). Built without LTO, as Arch.
-- As Arch Linux, against the system simdutf (@main/simdutf, linked) and
-- fast_float (@main/fast-float, headers), not the copies the release
-- tarball carries as Meson subprojects; fmt is the system one too.
-- Split as Arch Linux's vte3 pkgbase, with the development files apart:
--   main:       vte-urlencode-cwd, the shell profile script, the systemd
--               user scope defaults and translations (Arch's vte-common)
--   gtk3:       libvte-2.91 and its typelib (Arch's vte3)
--   gtk4:       libvte-2.91-gtk4 and its typelib (Arch's vte4)
--   dev:        headers, .so links, pkg-config files, GIRs, vapis and the
--               Glade catalog
--   gtk3-utils: the vte-2.91 test terminal (Arch's vte3-utils)
--   gtk4-utils: the vte-2.91-gtk4 test terminal (Arch's vte4-utils)
--   docs:       the API references (Arch's vte-docs)

metadata({
	name = "vte",
	repo = "main/gnome",
	version = version,
	revision = "2",
	-- No link-time optimisation, as Arch Linux (options=(!lto)).
	build_flags = {
		cflags = { remove = { "-flto=auto", "-ffat-lto-objects" } },
		ldflags = { remove = { "-flto=auto" } },
	},
	debug = { sub_package = true },
	description = "Virtual terminal emulator widget for GTK",
	website = "https://gitlab.gnome.org/GNOME/vte",
	git = "https://gitlab.gnome.org/GNOME/vte",
	license = "LGPL-3.0-or-later AND GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Christian Persch, Egmont Koblinger and the VTE contributors",
		website = "https://gitlab.gnome.org/GNOME/vte",
	},
	sub_packages = { "main", "gtk3", "gtk4", "dev", "gtk3-utils", "gtk4-utils", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		gtk3 = {},
		gtk4 = {},
		dev = {},
		["gtk3-utils"] = { "vte-2.91" },
		["gtk4-utils"] = { "vte-2.91-gtk4" },
		docs = {},
	},
	sub_provides = {
		main = {},
		gtk3 = { "libvte-2.91.so" },
		gtk4 = { "libvte-2.91-gtk4.so" },
		dev = {},
		["gtk3-utils"] = {},
		["gtk4-utils"] = {},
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
		gtk3 = {
			libs = { "libvte-2.91.so.0" },
			hints = { dnf = "vte291", pacman = "vte3", apt = "libvte-2.91-0" },
		},
		gtk4 = {
			libs = { "libvte-2.91-gtk4.so.0" },
			hints = { dnf = "vte291-gtk4", pacman = "vte4", apt = "libvte-2.91-gtk4-0" },
		},
	},
	tags = { "c++", "library", "terminal", "gtk", "gnome" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/vte/" .. series .. "/vte-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/vte/" .. series .. "/vte-" .. version .. ".tar.xz",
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
					"zoi:@core/fmt",
					"zoi:@core/fribidi:dev",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/gi-docgen",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gnutls",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/gperf",
					"zoi:@core/icu",
					"zoi:@core/lz4",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pcre2",
					"zoi:@core/pkgconf",
					"zoi:@core/systemd",
					"zoi:@core/systemd:libs",
					"zoi:@core/vala",
					"zoi:@main/at-spi2-core:dev",
					"zoi:@main/cairo:dev",
					"zoi:@main/fast-float",
					"zoi:@main/gnome/gtk3:dev",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/graphene:dev",
					"zoi:@main/pango:dev",
					"zoi:@main/simdutf:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
				},
			},
			gtk3 = {
				required = {
					"zoi:@core/fribidi",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/gnutls",
					"zoi:@core/icu",
					"zoi:@core/lz4",
					"zoi:@core/pcre2",
					"zoi:@core/systemd:libs",
					"zoi:@main/at-spi2-core",
					"zoi:@main/cairo",
					"zoi:@main/gnome/gtk3",
					"zoi:@main/gnome/vte",
					"zoi:@main/pango",
					"zoi:@main/simdutf",
				},
			},
			gtk4 = {
				required = {
					"zoi:@core/fribidi",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/gnutls",
					"zoi:@core/icu",
					"zoi:@core/lz4",
					"zoi:@core/pcre2",
					"zoi:@core/systemd:libs",
					"zoi:@main/cairo",
					"zoi:@main/gnome/gtk4",
					"zoi:@main/gnome/vte",
					"zoi:@main/graphene",
					"zoi:@main/pango",
					"zoi:@main/simdutf",
				},
			},
			dev = {
				required = {
					"zoi:@main/gnome/gtk3:dev",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gnome/vte:gtk3",
					"zoi:@main/gnome/vte:gtk4",
				},
			},
			["gtk3-utils"] = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@main/gnome/gtk3",
					"zoi:@main/gnome/vte:gtk3",
				},
			},
			["gtk4-utils"] = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@main/gnome/gtk4",
					"zoi:@main/gnome/vte:gtk4",
				},
			},
			docs = {},
		},
	},
})

local src = "vte-" .. version
local gtk3_files = {
	"usr/lib/libvte-2.91.so.*",
	"usr/lib/girepository-1.0/Vte-2.91.typelib",
}
local gtk4_files = {
	"usr/lib/libvte-2.91-gtk4.so.*",
	"usr/lib/girepository-1.0/Vte-3.91.typelib",
}
local dev_files = {
	"usr/include",
	"usr/lib/libvte-2.91.so",
	"usr/lib/libvte-2.91-gtk4.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
	"usr/share/glade",
	"usr/share/vala",
}
local gtk3_utils_files = {
	"usr/bin/vte-2.91",
	"usr/share/applications/org.gnome.Vte.App.Gtk3.desktop",
	"usr/share/xdg-terminals/org.gnome.Vte.App.Gtk3.desktop",
}
local gtk4_utils_files = {
	"usr/bin/vte-2.91-gtk4",
	"usr/share/applications/org.gnome.Vte.App.Gtk4.desktop",
	"usr/share/xdg-terminals/org.gnome.Vte.App.Gtk4.desktop",
}
local docs_files = { "usr/share/doc" }

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Ddocs=true", "-Dgtk3=true", "-Dgtk4=true", "-Db_lto=false" })
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	local by_sub = {
		gtk3 = gtk3_files,
		gtk4 = gtk4_files,
		dev = dev_files,
		["gtk3-utils"] = gtk3_utils_files,
		["gtk4-utils"] = gtk4_utils_files,
		docs = docs_files,
	}
	if sub == "main" then
		for _, list in pairs(by_sub) do
			files.remove(list)
		end
	else
		files.keep(by_sub[sub])
	end

	zlicense(src .. "/COPYING.LGPL3")
	zlicense(src .. "/COPYING.GPL3")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			test -x "$ROOT/usr/lib/vte-urlencode-cwd"
			test -f "$ROOT/etc/profile.d/vte.sh"
		]],
		-- Upstream's tests (the parser, the UTF-8 decoder, the
		-- scrollback, the regex engine), as Arch Linux runs them, then
		-- the staged libraries and typelibs.
		gtk3 = [[
			meson test -C build --print-errorlogs
			test -e "$ROOT/usr/lib/libvte-2.91.so.0"
			readelf -d "$ROOT/usr/lib/libvte-2.91.so.0" | grep -q 'libgnutls'
			readelf -d "$ROOT/usr/lib/libvte-2.91.so.0" | grep -q 'libsimdutf'
			# Neither bundled subproject was configured.
			if ls -d build/subprojects/simdutf* build/subprojects/fast_float* 2>/dev/null; then exit 1; fi
			test -s "$ROOT/usr/lib/girepository-1.0/Vte-2.91.typelib"
		]],
		gtk4 = [[
			test -e "$ROOT/usr/lib/libvte-2.91-gtk4.so.0"
			readelf -d "$ROOT/usr/lib/libvte-2.91-gtk4.so.0" | grep -q 'libgtk-4'
			test -s "$ROOT/usr/lib/girepository-1.0/Vte-3.91.typelib"
		]],
		dev = [[
			test -f "$ROOT/usr/include/vte-2.91/vte/vte.h"
			test -f "$ROOT/usr/include/vte-2.91-gtk4/vte/vte.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion vte-2.91)" = "$VER"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion vte-2.91-gtk4)" = "$VER"
			test -f "$ROOT/usr/share/vala/vapi/vte-2.91.vapi"
		]],
		["gtk3-utils"] = [[test -x "$ROOT/usr/bin/vte-2.91"]],
		["gtk4-utils"] = [[test -x "$ROOT/usr/bin/vte-2.91-gtk4"]],
		docs = [[ls "$ROOT"/usr/share/doc/*/index.html >/dev/null]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
