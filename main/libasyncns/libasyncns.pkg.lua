local version = ZOI.VERSION or "0.8"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The 0.8 release tarball; the hash matches Alpine Linux's APKBUILD
-- (sha512). Arch Linux builds three later git commits (no code changes
-- beyond build fixes, no release); upstream signs nothing.
local sha512 =
	"2daad3a2d9eb875e0575843d9e9e2787be6cbba89211fd073fa8898ff80e0a891c7da1a7b0ef70f306318cb3a963ecd65d53d24d08b5f6b98e7cd2a3b3bdcda7"

-- libasyncns, which runs getaddrinfo(), getnameinfo() and res_query() in
-- worker processes so a program can resolve names without blocking, as
-- Arch Linux builds it (shared only, linked --as-needed). The 2008
-- tarball's config.guess and config.sub predate arm64, so current ones
-- replace them (as Alpine Linux does). @core/pulseaudio uses it.
--   main: libasyncns.so.0
--   dev:  the header, libasyncns.so and the pkg-config file

metadata({
	name = "libasyncns",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "C library for executing name service queries asynchronously",
	website = "https://0pointer.de/lennart/projects/libasyncns/",
	git = "https://git.0pointer.net/libasyncns.git",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Lennart Poettering",
		website = "https://0pointer.de/lennart/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libasyncns.so" },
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
			libs = { "libasyncns.so.0" },
			hints = { dnf = "libasyncns", pacman = "libasyncns", apt = "libasyncns0" },
		},
	},
	tags = { "c", "library", "dns", "networking" },
	sources = {
		{
			url = "https://0pointer.de/lennart/projects/libasyncns/libasyncns-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- Current config.guess and config.sub.
					"zoi:@core/autoconf",
					"zoi:@core/gcc",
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
					"zoi:@main/libasyncns",
				},
			},
		},
	},
})

local src = "libasyncns-" .. version
local dev_files = { "usr/include", "usr/lib/libasyncns.so", "usr/lib/pkgconfig" }

function build()
	once.run("built", function()
		sh.run(
			[[
			cp -v /usr/share/autoconf/build-aux/config.guess /usr/share/autoconf/build-aux/config.sub "$SRC/"
		]],
			{ SRC = src }
		)
		autotools.configure(src, { "--sysconfdir=/etc", "--localstatedir=/var", "--disable-static" })
		-- Arch Linux's edit: link the library --as-needed.
		sh.run([[sed -i -e 's/ -shared / -Wl,-O1,--as-needed\0/g' "$SRC/libtool"]], { SRC = src })
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[
		find "$ROOT/usr/lib" -name '*.la' -delete
		rm -rf "$ROOT/usr/share/doc"
	]])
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
		-- Upstream's checks, then an asynchronous lookup of the loopback
		-- address through the staged library (no network needed).
		main = [[
			make -C "$SRC" check
			test -e "$ROOT/usr/lib/libasyncns.so.0"
			cat > t.c <<'EOF'
#include <asyncns.h>
#include <netdb.h>
#include <string.h>
#include <sys/socket.h>
#include <netinet/in.h>
int main(void) {
	asyncns_t *a = asyncns_new(2);
	struct sockaddr_in sin;
	char host[NI_MAXHOST];
	asyncns_query_t *q;
	if (!a)
		return 1;
	memset(&sin, 0, sizeof(sin));
	sin.sin_family = AF_INET;
	sin.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
	q = asyncns_getnameinfo(a, (struct sockaddr *) &sin, sizeof(sin),
		NI_NUMERICHOST, 1, 0);
	while (!asyncns_isdone(a, q))
		if (asyncns_wait(a, 1) < 0)
			return 2;
	if (asyncns_getnameinfo_done(a, q, host, sizeof(host), NULL, 0) != 0)
		return 3;
	asyncns_free(a);
	return strcmp(host, "127.0.0.1") == 0 ? 0 : 4;
}
EOF
			cc t.c -o t -I"$SRC/libasyncns" -L"$ROOT/usr/lib" -l:libasyncns.so.0
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./t
			rm t.c t
		]],
		dev = [[
			test -f "$ROOT/usr/include/asyncns.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libasyncns)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
