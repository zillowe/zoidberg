local version = ZOI.VERSION or "5.3.128"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag (upstream's own tarballs stopped at
-- Google Code); the hash matches Fedora's sources file and Alpine Linux's
-- sha512sums. Upstream publishes no signature.
local sha512 =
	"ad1148cb01d982be48ca35c027938e60fc86f2da3de14e994c3d390a6c5b13385893f2bd87d23c2d6cbd9015770ff72ef6fb1090b6ccf3bfd0812189e67fd3bd"

-- OpenPGM, the Pragmatic General Multicast (PGM, RFC 3208) reliable
-- multicast transport, as Arch Linux builds it (its libpgm): the
-- autotools build in openpgm/pgm, regenerated (autoreconf), with the
-- pkg-config template renamed to the 5.3 name configure expects (the
-- upstream commit Arch Linux cherry-picks, 240634b, is that rename alone),
-- and Fedora's two C99 fixes (patches/: <stdio.h> in a configure check,
-- <grp.h> for setgroups), which upstream has as a pull request and newer
-- compilers need. Headers stay in /usr/include/pgm-5.3 with openpgm-5.3.pc
-- (as Arch; ZeroMQ finds it by that name). ZeroMQ uses it for its pgm://
-- and epgm:// transports.
--   main: the library
--   dev:  headers, .so link and pkg-config file

metadata({
	name = "openpgm",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library implementing the Pragmatic General Multicast (PGM, RFC 3208) reliable transport protocol",
	website = "https://github.com/steve-o/openpgm",
	git = "https://github.com/steve-o/openpgm",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Steven McCoy and Miru Limited",
		website = "https://github.com/steve-o/openpgm",
	},
	-- Arch Linux's name.
	provides = { "libpgm" },
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libpgm-5.3.so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	sub_compat = {
		main = {
			libs = { "libpgm-5.3.so.0" },
			hints = { dnf = "openpgm", pacman = "libpgm", apt = "libpgm-5.3-0t64" },
		},
	},
	tags = { "c", "library", "networking", "multicast" },
	sources = {
		{
			url = "https://github.com/steve-o/openpgm/archive/refs/tags/release-"
				.. version:gsub("%.", "-")
				.. ".tar.gz",
			name = "openpgm-" .. version .. ".tar.gz",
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
					"zoi:@core/patch",
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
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
					"zoi:@main/openpgm",
				},
			},
		},
	},
})

local top = "openpgm-release-" .. version:gsub("%.", "-")
local src = top .. "/openpgm/pgm"
local dev_files = {
	"usr/include",
	"usr/lib/libpgm.so",
	"usr/lib/pkgconfig",
}

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			for p in "$PKGLUADIR"/patches/*.patch; do
				patch -d "$TOP" -Np1 -i "$p"
			done
			cd "$SRC"
			mv openpgm-5.2.pc.in openpgm-5.3.pc.in
			autoreconf -fi
		]],
			{ TOP = top, SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--sysconfdir=/etc",
			"--localstatedir=/var",
			"--disable-static",
		})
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

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- A program built against the staged library initialises PGM and
		-- reads the library's version.
		main = [[
			test -e "$ROOT/usr/lib/libpgm-5.3.so.0"
			# The headers and the .so link are in :dev: a whole copy to build with.
			all="$PWD/all"
			make -C "$SRC" DESTDIR="$all" install >/dev/null
			w="$(mktemp -d "$PWD/pgm-test.XXXXXX")"
			cat > "$w/t.c" <<'EOF'
#include <pgm/pgm.h>
#include <stdio.h>
int main(void)
{
	pgm_error_t *err = NULL;
	if (!pgm_init(&err)) {
		fprintf(stderr, "%s\n", err ? err->message : "pgm_init failed");
		return 1;
	}
	if (pgm_major_version != 5 || pgm_minor_version != 3)
		return 2;
	pgm_shutdown();
	return 0;
}
EOF
			cc -I"$all/usr/include/pgm-5.3" "$w/t.c" -o "$w/t" -L"$all/usr/lib" -lpgm
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$w/t"
			rm -rf "$w"
		]],
		dev = [[
			test -f "$ROOT/usr/include/pgm-5.3/pgm/pgm.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion openpgm-5.3)" = "$VER"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
