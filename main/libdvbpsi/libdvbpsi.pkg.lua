local version = ZOI.VERSION or "1.3.3"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- VideoLAN GitLab's archive of the release tag, as Arch Linux builds it;
-- the hash matches Arch Linux's PKGBUILD (sha512). Upstream signs
-- nothing.
local sha512 =
	"30bc8ce28754d6488b47f71e7e3adbb39e0d8927f7a8371fd146dbf42bb022fd2091bbf802c4554856de8c6a65a0773b0258e95a9c6b77e347fcf1b2e27261ee"

-- libdvbpsi, the MPEG-TS / DVB PSI table decoder and generator, as Arch
-- Linux builds it. VLC's transport stream demuxer and muxer use it
-- (@main/vlc:plugin-dvb).
-- Split into main (the library) and dev (headers, .so link and
-- pkg-config file; Arch keeps them in the one package).

metadata({
	name = "libdvbpsi",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library designed for decoding and generation of MPEG TS and DVB PSI tables",
	website = "https://www.videolan.org/developers/libdvbpsi.html",
	git = "https://code.videolan.org/videolan/libdvbpsi",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The VideoLAN team",
		website = "https://www.videolan.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libdvbpsi.so" },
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
			libs = { "libdvbpsi.so.10" },
			hints = { dnf = "libdvbpsi", pacman = "libdvbpsi", apt = "libdvbpsi10" },
		},
	},
	tags = { "c", "library", "broadcast", "mpeg-ts" },
	sources = {
		{
			url = "https://code.videolan.org/videolan/libdvbpsi/-/archive/" .. version .. "/libdvbpsi-" .. version .. ".tar.bz2",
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
					"zoi:@core/gcc",
					"zoi:@core/libtool",
					"zoi:@core/make",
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
				},
			},
			dev = {
				required = {
					"zoi:@main/libdvbpsi",
				},
			},
		},
	},
})

local src = "libdvbpsi-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libdvbpsi.so",
	"usr/lib/pkgconfig",
}

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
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
		-- Upstream's tests, then the staged library builds a PAT section whose
		-- CRC validates.
		main = [==[
			make -C "$SRC" check
			# The headers and the .so link are in :dev: a whole copy to build with.
			all="$PWD/all"
			make -C "$SRC" DESTDIR="$all" install >/dev/null
			cat > psi-test.c <<'EOF'
#include <stdbool.h>
#include <stdint.h>
#include <stdlib.h>
#include <dvbpsi/dvbpsi.h>
#include <dvbpsi/psi.h>
#include <dvbpsi/pat.h>
int main(void) {
	dvbpsi_t *enc = dvbpsi_new(NULL, DVBPSI_MSG_NONE);
	if (!enc) return 1;
	dvbpsi_pat_t pat;
	dvbpsi_pat_init(&pat, 1, 0, true);
	if (!dvbpsi_pat_program_add(&pat, 42, 0x100)) return 2;
	dvbpsi_psi_section_t *s = dvbpsi_pat_sections_generate(enc, &pat, 1);
	if (!s || s->i_table_id != 0 || !dvbpsi_ValidPSISection(s)) return 3;
	dvbpsi_DeletePSISections(s);
	dvbpsi_pat_empty(&pat);
	dvbpsi_delete(enc);
	return 0;
}
EOF
			cc -o psi-test psi-test.c -I"$all/usr/include" -L"$all/usr/lib" -ldvbpsi
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./psi-test
		]==],
		dev = [==[
			test -f "$ROOT/usr/include/dvbpsi/dvbpsi.h"
			# 1.3.3 still calls itself 1.3.2 there.
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libdvbpsi
		]==],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
