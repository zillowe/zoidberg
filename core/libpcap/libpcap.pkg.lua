local version = ZOI.VERSION or "1.11.1"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
local sha512 =
	"774934d8dde29c7ea56c360de97e667b7d8ebf30438c9c20527b88c6faf21bbd242288cd75e9cb210309b2de6013c1019a71cf6515494431c0ebe521a958c71e"
-- Release signing key (The Tcpdump Group), matches Arch's validpgpkeys.
local signing_key = "1F166A5742ABB9E0249A8D30E089DEF1D9C15D0D"

-- As Arch Linux builds it: USB, D-Bus, Bluetooth (bluez's headers; the
-- capture goes through Bluetooth sockets, nothing of libbluetooth is linked,
-- so bluez is a build dependency only, as in Arch) and nl80211 monitor mode
-- (libnl). Arch runs no tests; test() compiles and applies a filter with
-- the staged library, which needs no capture rights.

metadata({
	name = "libpcap",
	repo = "core",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "A system-independent interface for user-level packet capture",
	website = "https://www.tcpdump.org",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Tcpdump Group",
		website = "https://www.tcpdump.org",
	},
	bins = {
		"pcap-config",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libpcap.so.1" },
		hints = { dnf = "libpcap", pacman = "libpcap" },
	},
	tags = { "c", "library", "packet-capture", "networking" },
	sources = {
		{
			url = "https://www.tcpdump.org/release/libpcap-" .. version .. ".tar.xz",
			sha512 = sha512,
			sig = ".sig",
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bison",
					-- Bluetooth capture (the HCI and monitor headers).
					"zoi:@core/bluez:dev",
					"zoi:@core/dbus",
					"zoi:@core/flex",
					"zoi:@core/gcc",
					"zoi:@core/libnl",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/tar",
					"zoi:@core/xz",
				},
			},
		},
	},
	runtime = {
		required = {
			-- pcap-config is a shell script
			"zoi:@core/bash",
			"zoi:@core/dbus",
			"zoi:@core/glibc",
			"zoi:@core/libnl",
		},
	},
})

local src = "libpcap-" .. version

function build()
	-- As Arch (USB, D-Bus, Bluetooth and nl80211 support; IPv6 is always on
	-- in 1.11, so Arch's --enable-ipv6 is no longer a configure option).
	-- RDMA capture is disabled so the build machine's rdma-core is never
	-- picked up (Arch does not ship it either).
	autotools.configure(src, {
		"--enable-usb",
		"--enable-dbus",
		"--enable-bluetooth",
		"--disable-rdma",
		"--with-libnl",
	})
	autotools.make(src)
end

function package()
	autotools.install(src)
	-- Arch ships no static library (makepkg's !staticlibs); match it.
	sh.run([[rm "$ROOT/usr/lib/libpcap.a"]])
	zlicense(src .. "/LICENSE")
	zdoc(src .. "/CHANGES")
	zdoc(src .. "/CONTRIBUTING.md")
	zdoc(src .. "/README.md")
end

function test()
	-- A BPF filter compiled for Ethernet with the staged library, applied
	-- to a TCP packet to port 22 (matches) and one to port 80 (does not);
	-- the library linked to libnl; and the Bluetooth capture sources built
	-- in.
	sh.run([[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		"$ROOT/usr/bin/pcap-config" --libs | grep -q -- -lpcap
		readelf -d "$ROOT/usr/lib/libpcap.so.1" | grep -q 'libnl-genl-3'
		grep -q 'bluetooth-monitor' "$ROOT/usr/lib/libpcap.so.1"
		w="$(mktemp -d "$PWD/libpcap-test.XXXXXX")"
		cd "$w"
		cat > t.c <<'C'
#include <string.h>
#include <pcap/pcap.h>
static int match(struct bpf_program *f, int port)
{
	unsigned char p[54] = { 0 };
	p[12] = 0x08;                     /* IPv4 */
	p[14] = 0x45;                     /* version 4, header 20 bytes */
	p[16] = 0; p[17] = 40;            /* total length */
	p[23] = 6;                        /* TCP */
	p[36] = port >> 8; p[37] = port;  /* destination port */
	struct pcap_pkthdr h = { .caplen = sizeof(p), .len = sizeof(p) };
	return pcap_offline_filter(f, &h, p);
}
int main(void)
{
	pcap_t *d = pcap_open_dead(DLT_EN10MB, 65535);
	struct bpf_program f;
	if (pcap_compile(d, &f, "tcp dst port 22", 1, PCAP_NETMASK_UNKNOWN))
		return 1;
	int ok = match(&f, 22) && !match(&f, 80);
	pcap_freecode(&f);
	pcap_close(d);
	return ok ? 0 : 2;
}
C
		gcc -I"$ROOT/usr/include" t.c -o t -L"$ROOT/usr/lib" -lpcap
		./t
		cd - >/dev/null
		rm -rf "$w"
	]])
	return true
end
