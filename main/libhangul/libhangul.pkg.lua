local version = ZOI.VERSION or "0.2.0"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (GitHub release asset, with its generated
-- configure script); the hash matches Fedora's sources file (sha512).
-- Upstream signs nothing (Arch Linux builds the git tag).
local sha512 =
	"a8e1e70a91d51932bedc9b9d9e3099aba18d1b696cdc2395430076bf433855d0dbe807bc901f4eee4bd7bfda1e0079f73d58c6564a03e5f7828a7fe41c357c0a"

-- libhangul, the Korean input method library (Hangul jamo composition for
-- the 2-set, 3-set and other keyboards, and the Hanja dictionary), as
-- Arch Linux builds it, without static libraries (as Fedora). Fcitx 5's
-- Hangul engine (@main/fcitx5-hangul) and IBus's are built on it.
-- Upstream's test suite needs the check library, which is not packaged,
-- and is not part of the default build; test() composes a syllable with
-- the staged library instead.
-- Split into main (the library, its data, the hangul tool and the
-- translations) and dev (headers, .so link and pkg-config file; Arch
-- keeps them in the one package).

metadata({
	name = "libhangul",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Input method library for Korean",
	website = "https://github.com/libhangul/libhangul",
	git = "https://github.com/libhangul/libhangul",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Choe Hwanjin and the libhangul contributors",
		website = "https://github.com/libhangul/libhangul",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "hangul" },
		dev = {},
	},
	sub_provides = {
		main = { "libhangul.so" },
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
			libs = { "libhangul.so.1" },
			hints = { dnf = "libhangul", pacman = "libhangul", apt = "libhangul1" },
		},
	},
	tags = { "c", "library", "input-method", "i18n", "korean" },
	sources = {
		{
			url = "https://github.com/libhangul/libhangul/releases/download/libhangul-"
				.. version
				.. "/libhangul-"
				.. version
				.. ".tar.gz",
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
					"zoi:@main/libhangul",
				},
			},
		},
	},
})

local src = "libhangul-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libhangul.so",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static" })
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[rm -f "$ROOT"/usr/lib/libhangul.la]])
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
		-- The staged library composes ㅎ + ㅏ + ㄴ (g, k, s on the 2-set
		-- keyboard) into the syllable 한, and its Hanja table is there.
		main = [[
			test -e "$ROOT/usr/lib/libhangul.so.1"
			test -x "$ROOT/usr/bin/hangul"
			test -s "$ROOT/usr/share/libhangul/hanja/hanja.txt"
			# The headers and the .so link are in :dev: a whole copy to build with.
			all="$PWD/all"
			make -C "$SRC" DESTDIR="$all" install >/dev/null
			cat > hangul-test.c <<'EOF'
#include <hangul.h>
int main(void) {
	HangulInputContext *hic = hangul_ic_new("2");
	if (!hic) return 1;
	hangul_ic_process(hic, 'g');
	hangul_ic_process(hic, 'k');
	hangul_ic_process(hic, 's');
	const ucschar *preedit = hangul_ic_get_preedit_string(hic);
	int ok = preedit[0] == 0xD55C && preedit[1] == 0;
	hangul_ic_delete(hic);
	return ok ? 0 : 2;
}
EOF
			cc -o hangul-test hangul-test.c -I"$all/usr/include/hangul-1.0" -L"$all/usr/lib" -lhangul
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./hangul-test
		]],
		dev = [[
			test -f "$ROOT/usr/include/hangul-1.0/hangul.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libhangul)" = "$VER"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
