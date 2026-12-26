local version = ZOI.VERSION or "0.1.128"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GIMP's release tarball (download.gimp.org); the hash matches Fedora's
-- sources file (sha512). Upstream signs nothing (Arch Linux builds the git
-- tag).
local sha512 =
	"ce295226f9a0c98c22e1564306741e0588235dd3f420899978469949b3ddfd107c3c009e85279aed82055ece1689de7ded0a0f04974de89cff0ed585007b6290"
local series = version:match("^(%d+%.%d+)")

-- babl, the any-to-any pixel format conversion library of GEGL and GIMP,
-- as Arch Linux builds it: Little CMS colour management, the
-- introspection data, Vala API and gi-docgen reference, with its
-- conversion extensions (including the x86-64 microarchitecture-level
-- variants it picks at run time on x86-64; other architectures get the
-- generic ones). Upstream's tests run in test(), as Arch Linux's check().
-- Split into main (the library, extensions and typelib), dev (headers,
-- .so link, pkg-config file, GIR and vapi) and docs.

metadata({
	name = "babl",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Dynamic, any to any, pixel format conversion library",
	website = "https://gegl.org/babl/",
	git = "https://gitlab.gnome.org/GNOME/babl",
	license = "LGPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Øyvind Kolås and the babl contributors",
		website = "https://gegl.org/babl/",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "babl" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libbabl-0.1.so" },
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
			libs = { "libbabl-0.1.so.0" },
			hints = { dnf = "babl", pacman = "babl", apt = "libbabl-0.1-0" },
		},
	},
	tags = { "c", "library", "graphics", "color" },
	sources = {
		{
			url = {
				"https://download.gimp.org/pub/babl/" .. series .. "/babl-" .. version .. ".tar.xz",
				"https://src.fedoraproject.org/repo/pkgs/babl/babl-"
					.. version
					.. ".tar.xz/sha512/"
					.. sha512
					.. "/babl-"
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
					"zoi:@core/gcc",
					"zoi:@core/gi-docgen",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/lcms2:dev",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/vala",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/lcms2",
				},
			},
			dev = {
				required = {
					"zoi:@main/babl",
					-- Its .pc files require these.
					"zoi:@core/lcms2:dev",
				},
			},
			docs = {},
		},
	},
})

local src = "babl-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libbabl-0.1.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
	"usr/share/vala",
}
local doc_files = { "usr/share/doc" }

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Dwith-docs=true", "-Denable-gir=true" })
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
		-- Upstream's tests (Arch Linux's check()), then the staged library
		-- (with its staged extensions) converts an sRGB pixel to linear
		-- light and CIE Lab.
		main = [[
			meson test -C build --print-errorlogs
			test -e "$ROOT/usr/lib/libbabl-0.1.so.0"
			ls "$ROOT"/usr/lib/babl-0.1/*.so >/dev/null
			test -x "$ROOT/usr/bin/babl"
			test -s "$ROOT/usr/lib/girepository-1.0/Babl-0.1.typelib"
			cat > babl-test.c <<'EOF'
#include <babl/babl.h>
#include <math.h>
int main(void) {
	babl_init();
	unsigned char in[3] = { 255, 128, 0 };
	float lin[3], lab[3];
	babl_process(babl_fish(babl_format("R'G'B' u8"), babl_format("RGB float")), in, lin, 1);
	if (fabsf(lin[0] - 1.0f) > 1e-3 || fabsf(lin[1] - 0.2158f) > 1e-2 || lin[2] != 0.0f) return 1;
	babl_process(babl_fish(babl_format("R'G'B' u8"), babl_format("CIE Lab float")), in, lab, 1);
	if (lab[0] < 60 || lab[0] > 75) return 2;
	babl_exit();
	return 0;
}
EOF
			cc -o babl-test babl-test.c -I"$SRC" -Ibuild -Ibuild/babl -L"$ROOT/usr/lib" -l:libbabl-0.1.so.0 -lm
			BABL_PATH="$ROOT/usr/lib/babl-0.1" LD_LIBRARY_PATH="$ROOT/usr/lib" ./babl-test
		]],
		dev = [[
			test -f "$ROOT/usr/include/babl-0.1/babl/babl.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion babl-0.1)" = "$VER"
			test -s "$ROOT/usr/share/gir-1.0/Babl-0.1.gir"
			test -f "$ROOT/usr/share/vala/vapi/babl-0.1.vapi"
		]],
		docs = [[ls "$ROOT"/usr/share/doc/*/index.html >/dev/null]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
