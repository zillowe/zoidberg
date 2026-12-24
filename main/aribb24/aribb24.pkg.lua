local version = ZOI.VERSION or "1.0.3"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag, as Arch Linux builds it; the hash
-- matches Arch Linux's PKGBUILD (sha512). Upstream signs nothing.
-- patches/ holds upstream's later commit adding the missing libm link
-- (b089318), whose sha512 matches the PKGBUILD too.
local sha512 =
	"622cc0c3928fd6db0b5ab3921f27348c956af20f8c0133ad5d9bf4de3d199077d9f23cc86ae149a9f0d13c7ee5906ec95de3fb8388207160cebd1f0c59078c8f"

-- aribb24, the ARIB STD-B24 caption decoder (Japanese digital TV
-- subtitles), as Arch Linux builds it. VLC's ARIB subtitle decoder and
-- its DVB demuxer use it (@main/vlc:plugin-aribb24, plugin-dvb).
-- Split into main (the library) and dev (headers, .so link and
-- pkg-config file; Arch keeps them in the one package).

metadata({
	name = "aribb24",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A library for ARIB STD-B24, decoding JIS 8 bit characters and parsing MPEG-TS stream",
	website = "https://github.com/nkoriyama/aribb24",
	git = "https://github.com/nkoriyama/aribb24",
	license = "LGPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Naohiro Koriyama",
		website = "https://github.com/nkoriyama/aribb24",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libaribb24.so" },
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
			libs = { "libaribb24.so.0" },
			hints = { dnf = "aribb24", pacman = "aribb24", apt = "libaribb24-0" },
		},
	},
	tags = { "c", "library", "subtitles", "broadcast" },
	sources = {
		{
			url = "https://github.com/nkoriyama/aribb24/archive/v" .. version .. "/aribb24-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
		{ path = "patches/aribb24-1.0.3-add-missing-libm.patch" },
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/gcc",
					"zoi:@core/libpng",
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
					"zoi:@core/glibc",
					"zoi:@core/libpng",
				},
			},
			dev = {
				required = {
					"zoi:@main/aribb24",
				},
			},
		},
	},
})

local src = "aribb24-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libaribb24.so",
	"usr/lib/pkgconfig",
}

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/aribb24-1.0.3-add-missing-libm.patch"
			cd "$SRC" && autoreconf -fiv
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static" })
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[rm -f "$ROOT"/usr/lib/*.la]])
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
		-- A decoder instance is created and its parser and decoder are set up
		-- with the staged library.
		main = [==[
			# The headers and the .so link are in :dev: a whole copy to build with.
			all="$PWD/all"
			make -C "$SRC" DESTDIR="$all" install >/dev/null
			cat > arib-test.c <<'EOF'
#include <stddef.h>
#include <aribb24/aribb24.h>
#include <aribb24/parser.h>
#include <aribb24/decoder.h>
int main(void) {
	arib_instance_t *a = arib_instance_new(NULL);
	if (!a) return 1;
	if (!arib_get_parser(a) || !arib_get_decoder(a)) return 2;
	arib_instance_destroy(a);
	return 0;
}
EOF
			cc -o arib-test arib-test.c -I"$all/usr/include" -L"$all/usr/lib" -laribb24
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./arib-test
		]==],
		dev = [==[
			test -f "$ROOT/usr/include/aribb24/aribb24.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" aribb24
		]==],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
