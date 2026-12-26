local version = ZOI.VERSION or "0.2.7"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- VideoLAN GitLab's archive of the release tag, as Arch Linux builds it;
-- the hash matches Arch Linux's PKGBUILD (sha512). Upstream signs
-- nothing.
local sha512 =
	"1f4f9aa40586d5984b30dd8972c258ef5003a60f2ab91ec56aff702be406e3d10a24868de0f188d215dbc497db23f734ffbcc8dcbc7b51de8edcfcbac7c0052e"

-- aribb25, the ARIB STD-B25 descrambler for Japanese digital TV transport
-- streams (with a B-CAS card through PC/SC), as Arch Linux builds it: the
-- library only (upstream's build has no b25 tool). VLC's ARIB CAM stream
-- filter uses it (@main/vlc:plugin-aribb25).
-- Split into main (the library) and dev (headers, .so link and
-- pkg-config file; Arch keeps them in the one package).

metadata({
	name = "aribb25",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Basic implementation of the ARIB STD-B25 public system",
	website = "https://code.videolan.org/videolan/aribb25",
	git = "https://code.videolan.org/videolan/aribb25",
	license = "ISC",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "MOGI Kazuhiro, the VideoLAN team and the aribb25 contributors",
		website = "https://code.videolan.org/videolan/aribb25",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libaribb25.so" },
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
			libs = { "libaribb25.so.0" },
			hints = { dnf = "aribb25", pacman = "aribb25", apt = "libaribb25-0" },
		},
	},
	tags = { "c", "library", "broadcast", "cli" },
	sources = {
		{
			url = "https://code.videolan.org/videolan/aribb25/-/archive/" .. version .. "/aribb25-" .. version .. ".tar.bz2",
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
					"zoi:@core/pcsclite",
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
					"zoi:@core/pcsclite",
				},
			},
			dev = {
				required = {
					"zoi:@main/aribb25",
				},
			},
		},
	},
})

local src = "aribb25-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libaribb25.so",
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
		-- Upstream sets PCSC_LIBS, which the library is linked with, only
		-- for macOS.
		autotools.configure(src, { "--disable-static", "PCSC_LIBS=-lpcsclite" })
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

	zlicense(src .. "/LICENCE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- A descrambler instance is created and released with the staged
		-- library (no card is needed for that).
		main = [==[
			readelf -d "$ROOT/usr/lib/libaribb25.so.0" | grep -q 'NEEDED.*libpcsclite'
			cat > b25-test.c <<'EOF'
#include <arib_std_b25.h>
int main(void) {
	ARIB_STD_B25 *b = create_arib_std_b25();
	if (!b) return 1;
	if (b->set_multi2_round(b, 4) < 0) return 2;
	b->release(b);
	return 0;
}
EOF
			cc -o b25-test b25-test.c -I"$SRC/src" -L"$ROOT/usr/lib" -l:libaribb25.so.0
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./b25-test
		]==],
		dev = [==[
			test -f "$ROOT/usr/include/aribb25/arib_std_b25.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" aribb25
		]==],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
