local version = ZOI.VERSION or "2.41.5"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file (sha512),
-- and its sha256 GNOME's own checksum file. GNOME publishes no signature
-- for it (Arch Linux builds the git tag, unsigned).
local sha512 =
	"401ad2708a4b1d697371c8b90d583a2a71217a50fe1c81d6fe231840e8b1c156794c1e1620fc9a1cc0c20db43bb2e3275909a2873966498808c912c7f0e07cbf"
local series = version:match("^(%d+%.%d+)")

-- System monitoring data (CPU, memory, processes, mounts, network) for
-- GNOME System Monitor, gnome-shell extensions and applets, built as Arch
-- Linux's libgtop with autotools: introspection data and the gtk-doc
-- reference, linked with --as-needed as Arch. The release tarball carries
-- its configure script, so Arch's autoreconf (for its git checkout) is not
-- needed. Split into main (the library, typelib and libgtop_server2), dev
-- (headers, .so link, pkg-config file and GIR) and docs (the API
-- reference and the Info manual).

metadata({
	name = "libgtop",
	repo = "main/gnome",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Library for collecting system monitoring data",
	website = "https://gitlab.gnome.org/GNOME/libgtop",
	git = "https://gitlab.gnome.org/GNOME/libgtop",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Martin Baulig, Benoît Dejean and the libgtop contributors",
		website = "https://gitlab.gnome.org/GNOME/libgtop",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libgtop-2.0.so" },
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
			libs = { "libgtop-2.0.so.11" },
			hints = { dnf = "libgtop2", pacman = "libgtop", apt = "libgtop-2.0-11" },
		},
	},
	tags = { "c", "library", "monitoring", "system-info", "gnome" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/libgtop/" .. series .. "/libgtop-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/libgtop/" .. series .. "/libgtop-" .. version .. ".tar.xz",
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
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/gtk-doc",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/texinfo",
					"zoi:@core/xorg/libxau:dev",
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
					"zoi:@core/xorg/libxau",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/gnome/libgtop",
				},
			},
			docs = {},
		},
	},
})

local src = "libgtop-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libgtop-2.0.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
}
local docs_files = { "usr/share/gtk-doc", "usr/share/info" }

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--sysconfdir=/etc",
			"--localstatedir=/var",
			"--libexecdir=/usr/lib",
			"--enable-gtk-doc",
			"--disable-static",
		})
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	files.remove({ "usr/lib/*.la" })
	-- Upstream installs it setuid root for systems without /proc: on Linux
	-- it needs no privileges (Fedora strips the bit too).
	sh.run([[chmod 755 "$ROOT/usr/lib/libgtop_server2"]])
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
		-- The staged library reads this machine's memory, CPU and this
		-- process from /proc.
		main = [[
			test -e "$ROOT/usr/lib/libgtop-2.0.so.11"
			test -s "$ROOT/usr/lib/girepository-1.0/GTop-2.0.typelib"
			cat > gtop-test.c <<'EOF'
#include <glibtop.h>
#include <glibtop/cpu.h>
#include <glibtop/mem.h>
#include <glibtop/procstate.h>
#include <unistd.h>
int main(void) {
	glibtop_init();
	glibtop_mem mem;
	glibtop_get_mem(&mem);
	if (mem.total == 0) return 1;
	glibtop_cpu cpu;
	glibtop_get_cpu(&cpu);
	if (cpu.total == 0) return 2;
	glibtop_proc_state st;
	glibtop_get_proc_state(&st, getpid());
	if (st.cmd[0] == '\0') return 3;
	glibtop_close();
	return 0;
}
EOF
			cc -o gtop-test gtop-test.c -I"$SRC" -I"$SRC/include" -I"$SRC/sysdeps/linux" \
				-L"$ROOT/usr/lib" -l:libgtop-2.0.so.11 $(pkg-config --cflags --libs glib-2.0)
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./gtop-test
		]],
		dev = [[
			test -f "$ROOT/usr/include/libgtop-2.0/glibtop.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libgtop-2.0)" = "$VER"
			test -s "$ROOT/usr/share/gir-1.0/GTop-2.0.gir"
		]],
		docs = [[ls "$ROOT"/usr/share/gtk-doc/html/libgtop/index.html >/dev/null]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
