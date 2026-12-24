local version = ZOI.VERSION or "2.3.3"
local sh = REQUIRE("sh")
-- Upstream publishes no signature; this is GitHub's archive of the v2.3.3
-- tag, as Arch Linux uses it. The hash matches Arch Linux's PKGBUILD
-- (sha512).
local sha512 =
	"d0495aa700984dcc82f85cf7c8125cc10505a8a077fceec45b7fd2bec9c389966381682842e886469fa49239badd9442403d091c2ae5282685085e8262396387"

-- Virtual Distributed Ethernet: virtual switches (vde_switch), plugs,
-- cables and wire emulators (wirefilter) connecting emulators such as QEMU
-- (its VDE network backend), with libvdeplug and the other libraries.
-- Built as Arch Linux builds it (autoreconf, the experimental features,
-- helpers in /usr/lib/vde2, -std=gnu17 for GCC 15), with libpcap for
-- vde_pcapplug and the packet dump plugin. Differences from Arch Linux:
-- no vde_cryptcab, the encrypted cable, which needs wolfSSL (not
-- packaged). Upstream has no test suite: test() runs a switch and plugs
-- into it with a program built against the staged libvdeplug.

metadata({
	name = "vde2",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Virtual Distributed Ethernet for emulators like QEMU",
	website = "https://github.com/virtualsquare/vde-2",
	git = "https://github.com/virtualsquare/vde-2",
	license = "GPL-2.0-or-later AND LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Renzo Davoli and the VirtualSquare contributors",
		website = "https://www.virtualsquare.org/",
	},
	bins = { "dpipe", "vde_plug", "vde_plug2tap", "vde_switch", "wirefilter" },
	provides = { "libvdehist.so", "libvdemgmt.so", "libvdeplug.so", "libvdesnmp.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "vde_switch" },
		libs = { "libvdeplug.so.3" },
		hints = { dnf = "vde2", pacman = "vde2", apt = "vde2" },
	},
	tags = { "c", "network", "virtualization", "ethernet" },
	sources = {
		{
			url = "https://github.com/virtualsquare/vde-2/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "vde2-" .. version .. ".tar.gz",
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
					"zoi:@core/libpcap",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/libpcap",
		},
	},
})

local src = "vde-2-" .. version

function prepare()
	sh.run([[cd "$SRC" && autoreconf -fiv]], { SRC = src })
end

function build()
	sh.run(
		[[
		export CFLAGS="${CFLAGS:-} -std=gnu17"
		cd "$SRC"
		./configure --prefix=/usr --sbindir=/usr/bin --sysconfdir=/etc \
			--libexecdir=/usr/lib/vde2 --enable-experimental --disable-cryptcab
		make V=1
	]],
		{ SRC = src }
	)
end

function package()
	sh.run(
		[[
		make -C "$SRC" DESTDIR="$ROOT" install
		cd "$SRC"
		install -vDm644 README Changelog doc/README.* doc/*-HOWTO -t "$ROOT/usr/share/doc/vde2/"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.libvdeplug")
end

function test()
	-- A switch on a socket directory; a program built against the staged
	-- libvdeplug plugs into it; then the switch is shut down through its
	-- management socket.
	sh.run([[
		w="$(mktemp -d "$PWD/vde-test.XXXXXX")"
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		"$ROOT/usr/bin/vde_switch" -s "$w/sw" -M "$w/mgmt" -p "$w/pid" -d
		for i in 1 2 3 4 5 6 7 8 9 10; do test -S "$w/mgmt" && break; sleep 0.5; done
		cat > "$w/t.c" <<'C'
#include <stddef.h>
#include <libvdeplug.h>
int main(int argc, char **argv)
{
	VDECONN *c = vde_open(argv[1], "zoi", NULL);
	if (!c)
		return 1;
	return vde_close(c) == 0 ? 0 : 2;
}
C
		gcc -I"$ROOT/usr/include" "$w/t.c" -o "$w/t" -L"$ROOT/usr/lib" -lvdeplug
		"$w/t" "$w/sw"
		kill "$(cat "$w/pid")"
		rm -rf "$w"
	]])
	return true
end
