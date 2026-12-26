local version = ZOI.VERSION or "0.3.19"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file (sha512),
-- and its sha256 GNOME's own checksum file. GNOME publishes no signature for
-- it (Arch Linux builds the git tag, unsigned).
local sha512 =
	"d001bc4af5a28989be46cbe04607c4467ad7ed049adeae732844cd1830e909eccca1b1aba06a989e23a14b5eee20f16e02b6c63a7fef15999010d692e06a2569"
local series = version:match("^(%d+%.%d+)")

-- Grilo, GNOME's framework for discovering and browsing media
-- sources (GNOME Music, Totem), as Arch Linux builds it: libgrilo, libgrlnet
-- (libsoup 3) and libgrlpls (playlists with totem-pl-parser), the
-- grl-inspect and grl-launch tools, introspection data, the Vala API and the
-- gtk-doc reference. The GTK 3 test UI is off, as in Arch Linux.
-- Split into main (the libraries, typelibs and tools), dev (headers, .so
-- links, pkg-config files, GIRs and vapis) and docs.

local sources = {
	{
		url = {
			"https://download.gnome.org/sources/grilo/" .. series .. "/grilo-" .. version .. ".tar.xz",
			"https://ftp.gnome.org/pub/GNOME/sources/grilo/" .. series .. "/grilo-" .. version .. ".tar.xz",
		},
		sha512 = sha512,
	},
}

metadata({
	name = "grilo",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Framework that provides access to various sources of multimedia content",
	website = "https://wiki.gnome.org/Projects/Grilo",
	git = "https://gitlab.gnome.org/GNOME/grilo",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Igalia and the Grilo contributors",
		website = "https://gitlab.gnome.org/GNOME/grilo",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "grl-inspect-0.3", "grl-launch-0.3" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libgrilo-0.3.so", "libgrlnet-0.3.so", "libgrlpls-0.3.so" },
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
			libs = { "libgrilo-0.3.so.0", "libgrlnet-0.3.so.0", "libgrlpls-0.3.so.0" },
			hints = { dnf = "grilo", pacman = "grilo", apt = "libgrilo-0.3-0" },
		},
	},
	tags = { "c", "library", "multimedia", "gnome" },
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
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/gtk-doc",
					"zoi:@core/libxml2",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/vala",
					"zoi:@main/gnome/totem-pl-parser:dev",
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
					"zoi:@core/libxml2",
					"zoi:@main/gnome/totem-pl-parser",
					"zoi:@main/libsoup3",
				},
				optional = {
					"zoi:@main/gnome/grilo-plugins: plugins for grilo",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@core/libxml2",
					"zoi:@main/gnome/grilo",
					"zoi:@main/gnome/totem-pl-parser:dev",
					"zoi:@main/libsoup3:dev",
				},
			},
			docs = {},
		},
	},
})

local src = "grilo-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libgrilo-0.3.so",
	"usr/lib/libgrlnet-0.3.so",
	"usr/lib/libgrlpls-0.3.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
	"usr/share/vala",
}
local docs_files = {
	"usr/share/gtk-doc",
}

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Denable-test-ui=false",
			"-Denable-gtk-doc=true",
			"-Denable-vala=true",
			"-Dsoup3=true",
		})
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
		-- Upstream's tests (as Arch Linux's check()), then the staged
		-- libraries and tools.
		main = [[
			# GLib looks up the proxy in the settings schemas; an install hook
			# compiles them, which does not run here.
			glib-compile-schemas /usr/share/glib-2.0/schemas
			meson test -C build --print-errorlogs
			readelf -d "$ROOT/usr/lib/libgrlnet-0.3.so.0" | grep -q 'libsoup-3.0'
			readelf -d "$ROOT/usr/lib/libgrlpls-0.3.so.0" | grep -q 'libtotem-plparser'
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/grl-inspect-0.3" --help >/dev/null
			test -x "$ROOT/usr/bin/grl-launch-0.3"
			test -s "$ROOT/usr/lib/girepository-1.0/Grl-0.3.typelib"
		]],
		dev = [[
			test -f "$ROOT/usr/include/grilo-0.3/grilo.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion grilo-0.3)" = "$VER"
			test -s "$ROOT/usr/share/gir-1.0/Grl-0.3.gir"
			test -f "$ROOT/usr/share/vala/vapi/grilo-0.3.vapi"
		]],
		docs = [[test -d "$ROOT/usr/share/gtk-doc/html/grilo"]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
