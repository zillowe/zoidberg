local version = ZOI.VERSION or "1.12.0"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The release tarball (GitLab's release asset, the file Fedora's sources
-- file lists); the hash matches Fedora's SHA512. It is also checked against
-- its signature, made with Victor Toso's key, one Arch Linux lists for the
-- signed tag.
local sha512 =
	"13647b6df14443f7e39bc09bd47be93fcd9f367ecfd7b13f3dac15e2614ad8a812d6077e070b2dc0f49f68f022881ad2fa59bac92f7731032358658a522e6572"
local signing_keys = {
	"206D3B352F566F3B0E6572E997D9123DE37A484F",
}

-- libosinfo, the GObject library over the osinfo database, as Arch Linux
-- builds it: with -Werror dropped, upstream's fix for libxml2 2.14's
-- deprecations (patches/, the commit Arch Linux cherry-picks), hwdata's
-- PCI and USB ID files, GObject introspection, the Vala API and the gtk-doc
-- reference. localsearch identifies disc images with it.
--   main: libosinfo-1.0.so.0, the typelib, osinfo-detect, osinfo-query and
--         osinfo-install-script, and the translations
--   dev:  the headers, .so link, pkg-config file, GIR and Vala API
--   docs: the API reference (gtk-doc)

metadata({
	name = "libosinfo",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "GObject based library API for managing information about operating systems, hypervisors and the (virtual) hardware devices they can support",
	website = "https://libosinfo.org/",
	git = "https://gitlab.com/libosinfo/libosinfo",
	license = "GPL-2.0-or-later AND LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The libosinfo project",
		website = "https://libosinfo.org/",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "osinfo-detect", "osinfo-install-script", "osinfo-query" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libosinfo-1.0.so" },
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
			libs = { "libosinfo-1.0.so.0" },
			hints = { dnf = "libosinfo", pacman = "libosinfo", apt = "libosinfo-1.0-0" },
		},
	},
	tags = { "c", "library", "gobject", "virtualization", "osinfo" },
	sources = {
		{
			url = "https://gitlab.com/libosinfo/libosinfo/-/releases/v"
				.. version
				.. "/downloads/libosinfo-"
				.. version
				.. ".tar.xz",
			sha512 = sha512,
			sig = ".asc",
			keys = signing_keys,
		},
	},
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
					"zoi:@core/hwdata",
					"zoi:@core/libxml2",
					"zoi:@core/libxslt",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					-- pod2man
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
					"zoi:@core/vala",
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
					"zoi:@core/hwdata",
					"zoi:@core/libxml2",
					"zoi:@core/libxslt",
					"zoi:@main/libsoup3",
					"zoi:@main/osinfo-db",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/libosinfo",
				},
			},
			docs = {},
		},
	},
})

local src = "libosinfo-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libosinfo-1.0.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
	"usr/share/vala",
}

function prepare()
	once.run("prepared", function()
		sh.run([[
			sed -i "s/'-Werror'//" "$SRC/meson.build"
			patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/libxml2-2.14.patch"
		]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		-- pod2man is in Perl's script directory, which only login shells have
		-- on PATH.
		sh.run([[printf "[binaries]\npod2man = '/usr/bin/core_perl/pod2man'\n" > pod2man.ini]])
		meson.setup(src, "build", {
			"--native-file=pod2man.ini",
			"-Dwith-usb-ids-path=/usr/share/hwdata/usb.ids",
			"-Dwith-pci-ids-path=/usr/share/hwdata/pci.ids",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.remove(dev_files)
		files.remove({ "usr/share/gtk-doc" })
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "docs" then
		files.keep({ "usr/share/gtk-doc" })
	end

	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.LIB")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "main" then
		-- Upstream's tests (as Arch Linux's check()), then the staged
		-- library and tools.
		meson.test("build")
		sh.run([[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			test -s "$ROOT/usr/lib/girepository-1.0/Libosinfo-1.0.typelib"
			"$ROOT/usr/bin/osinfo-query" --help >/dev/null
			"$ROOT/usr/bin/osinfo-detect" --help >/dev/null
		]])
	elseif sub == "dev" then
		sh.run([[
			test -f "$ROOT/usr/include/libosinfo-1.0/osinfo/osinfo.h"
			test -s "$ROOT/usr/share/gir-1.0/Libosinfo-1.0.gir"
			test -s "$ROOT/usr/share/vala/vapi/libosinfo-1.0.vapi"
			grep -q "^Version: $VER" "$ROOT/usr/lib/pkgconfig/libosinfo-1.0.pc"
		]], { VER = version })
	elseif sub == "docs" then
		sh.run([[test -d "$ROOT/usr/share/gtk-doc/html/Libosinfo"]])
	end
	return true
end
