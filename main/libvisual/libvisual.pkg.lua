local version = ZOI.VERSION or "0.4.2"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Fedora's sources file and
-- Gentoo's Manifest (sha512). Upstream publishes no signature.
local sha512 =
	"88634c27cd5de149d08141fb68d86a85320513208426f412541ab6aa985069683c17437fd0f49d6dafdd811a516f1f9268a2cf2146a3b55332280d7930f59b55"

-- Libvisual, the abstraction layer between audio players and audio
-- visualisation plugins, as Fedora builds it (Arch Linux dropped it):
-- regenerated autotools, with Fedora's patches (patches/: the library
-- honours LDFLAGS, and C99 prototypes upstream merged on its 0.4 branch),
-- the translations and lv-tool, which shows a visualisation in an SDL 1.2
-- window (@main/sdl12-compat). @main/gstreamer/gst-plugins-base builds its libvisual
-- element on it, as Fedora's does. The 0.4 visualisation plugins
-- (libvisual-plugins) are not packaged: no maintained distribution ships
-- them any more. Split:
--   main:  libvisual-0.4.so.0 and its translations
--   tools: lv-tool-0.4 and its manual page
--   dev:   the headers, .so link and pkg-config file

metadata({
	name = "libvisual",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Abstraction library between audio players and audio visualisation plugins",
	website = "https://libvisual.org/",
	git = "https://github.com/Libvisual/libvisual",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Dennis Smit, Sepp Wijnands and the Libvisual contributors",
		website = "https://libvisual.org/",
	},
	sub_packages = { "main", "tools", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		tools = { "lv-tool-0.4" },
		dev = {},
	},
	sub_provides = {
		main = { "libvisual-0.4.so" },
		tools = {},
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
			libs = { "libvisual-0.4.so.0" },
			hints = { dnf = "libvisual", apt = "libvisual-0.4-0" },
		},
	},
	tags = { "c", "library", "audio", "visualization", "multimedia" },
	sources = {
		{
			url = "https://github.com/Libvisual/libvisual/releases/download/libvisual-"
				.. version
				.. "/libvisual-"
				.. version
				.. ".tar.bz2",
			sha512 = sha512,
		},
		{ path = "patches/libvisual-0.4.2-respect-environment-ldflags.patch" },
		{ path = "patches/libvisual-c99.patch" },
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/autoconf",
					"zoi:@core/autoconf-archive",
					"zoi:@core/automake",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@main/sdl12-compat:dev",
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
			tools = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@main/libvisual",
					"zoi:@main/sdl12-compat",
				},
			},
			dev = {
				required = {
					"zoi:@main/libvisual",
				},
			},
		},
	},
})

local src = "libvisual-" .. version

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			patch -Np1 -i ../libvisual-0.4.2-respect-environment-ldflags.patch
			patch -Np1 -i ../libvisual-c99.patch
			autoreconf -fiv
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static" })
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, then each sub-package keeps its files; no libtool
	-- archives.
	autotools.install(src)
	files.remove({ "usr/lib/*.la" })
	if sub == "main" then
		files.keep({ "usr/lib/libvisual-0.4.so.*", "usr/share/locale" })
	elseif sub == "tools" then
		files.keep({ "usr/bin", "usr/share/man/man1" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/libvisual-0.4.so", "usr/lib/pkgconfig" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The library initialises through the staged headers.
		main = [[
			test -e "$ROOT/usr/lib/libvisual-0.4.so.0"
			w="$(mktemp -d "$PWD/libvisual-test.XXXXXX")"
			cat > "$w/t.c" <<'EOF'
#include <string.h>
#include <libvisual/libvisual.h>
int main(int argc, char **argv)
{
	if (visual_init(&argc, &argv) != 0)
		return 1;
	if (strncmp(visual_get_version(), "0.4", 3) != 0)
		return 2;
	return visual_quit();
}
EOF
			cc -I"$PWD/$SRC" -I"$PWD/$SRC/libvisual" "$w/t.c" -o "$w/t" \
				-L"$PWD/$SRC/libvisual/.libs" -lvisual-0.4
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$w/t"
			rm -rf "$w"
		]],
		tools = [[
			export LD_LIBRARY_PATH="$PWD/$SRC/libvisual/.libs"
			# --version prints and exits with 1
			{ "$ROOT/usr/bin/lv-tool-0.4" --version || true; } | grep -F "$VER"
			test -f "$ROOT/usr/share/man/man1/lv-tool-0.4.1"
		]],
		dev = [[
			test -f "$ROOT/usr/include/libvisual-0.4/libvisual/libvisual.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libvisual-0.4)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
