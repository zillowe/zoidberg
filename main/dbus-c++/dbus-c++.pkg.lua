local version = ZOI.VERSION or "0.9.0"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The SourceForge release tarball; the hash is the sha512 in Arch Linux's
-- PKGBUILD. Upstream signs nothing (and has made no release since 2011).
local sha512 =
	"7acebbb4254b2886cc0f05c5ddeeeac0b5863c5552d32249463b89380b0b95b8225c80bd98b8c7fcaada42ab770b5eff41b15390cd0d78bf1ee322ac6c2de319"

-- dbus-c++, C++ bindings for libdbus with a GLib main loop integration, as
-- Arch Linux builds it: its five patches (GCC 4.7+ includes, threading
-- disabled, writechar, template operators, received-message copies;
-- patches/, matching its sha512sums), the build regenerated with
-- autoreconf, shared only, GLib on and Ecore off, linked --as-needed; with
-- the dbusxx-xml2cpp and dbusxx-introspect code generators (expat).
-- @core/libffado builds its D-Bus control server with it.
--   main: libdbus-c++-1.so.0, libdbus-c++-glib-1.so.0, the generators
--   dev:  the headers, the .so links and the pkg-config files

metadata({
	name = "dbus-c++",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "C++ API for D-Bus",
	website = "https://sourceforge.net/projects/dbus-cplusplus/",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Paolo Durante, Andreas Volz and the dbus-c++ contributors",
		website = "https://sourceforge.net/projects/dbus-cplusplus/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "dbusxx-introspect", "dbusxx-xml2cpp" },
		dev = {},
	},
	sub_provides = {
		main = { "libdbus-c++-1.so", "libdbus-c++-glib-1.so" },
		dev = {},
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
			libs = { "libdbus-c++-1.so.0" },
			hints = { dnf = "dbus-c++", pacman = "dbus-c++", apt = "libdbus-c++-1-0v5" },
		},
	},
	tags = { "c++", "library", "dbus", "ipc" },
	sources = {
		{
			url = {
				"https://sourceforge.net/projects/dbus-cplusplus/files/dbus-c%2B%2B/"
					.. version
					.. "/libdbus-c%2B%2B-"
					.. version
					.. ".tar.gz",
				"https://distfiles.gentoo.org/distfiles/76/libdbus-c%2B%2B-" .. version .. ".tar.gz",
			},
			name = "libdbus-c++-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/dbus",
					"zoi:@core/expat",
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/dbus",
					"zoi:@core/expat",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@main/dbus-c++",
				},
			},
		},
	},
})

local src = "libdbus-c++-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libdbus-c++-1.so",
	"usr/lib/libdbus-c++-glib-1.so",
	"usr/lib/pkgconfig",
}

function prepare()
	-- Arch Linux's prepare().
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			p="$PKGLUADIR/patches"
			patch -Np0 -i "$p/dbus-c++-0.9.0-gcc47.patch"
			patch -Np1 -i "$p/dbus-c++-0.9.0-disable-threading.patch"
			patch -Np1 -i "$p/dbus-c++-0.9.0-fix-writechar.patch"
			patch -Np1 -i "$p/dbus-c++-0.9.0-template-operators.patch"
			patch -Np1 -i "$p/dbus-c++-0.9.0-copy_data_from_received_message.patch"
			autoreconf -vfi
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-ecore", "--disable-static", "--enable-glib" })
		-- Arch Linux's edit: link --as-needed.
		sh.run([[sed -i -e 's/ -shared / -Wl,-O1,--as-needed\0/g' "$SRC/libtool"]], { SRC = src })
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[find "$ROOT/usr/lib" -name '*.la' -delete]])
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- No bus here: the generator turns an introspection file into a
		-- proxy and an adaptor that compile against the sources' headers,
		-- and the libraries link.
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			test -e "$ROOT/usr/lib/libdbus-c++-1.so.0"
			readelf -d "$ROOT/usr/lib/libdbus-c++-glib-1.so.0" | grep -q 'libglib-2.0'
			cat > t.xml <<'EOF'
<node>
  <interface name="org.zoi.Test">
    <method name="Twice">
      <arg type="i" name="x" direction="in"/>
      <arg type="i" name="y" direction="out"/>
    </method>
  </interface>
</node>
EOF
			"$ROOT/usr/bin/dbusxx-xml2cpp" t.xml --proxy=t-proxy.h --adaptor=t-adaptor.h
			printf '#include <dbus-c++/dbus.h>\n#include "t-proxy.h"\n#include "t-adaptor.h"\nint main() { return 0; }\n' > t.cpp
			c++ t.cpp -o t -I"$SRC/include" $(pkg-config --cflags dbus-1) -L"$ROOT/usr/lib" -l:libdbus-c++-1.so.0
			./t
			rm t.xml t-proxy.h t-adaptor.h t.cpp t
		]],
		dev = [[
			test -f "$ROOT/usr/include/dbus-c++-1/dbus-c++/dbus.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion dbus-c++-1)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
