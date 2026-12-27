local version = ZOI.VERSION or "0.15.1"
local sh = REQUIRE("sh")
-- Upstream publishes no signature; this is GitHub's archive of the tag,
-- pinned by Fedora's sources file for device-mapper-multipath (sha512;
-- Fedora's spec names the same archive URL). Arch Linux builds the git
-- tag.
local sha512 =
	"14227c5268a765aad145e9a5cb8abff539bb5391ac158f4b20a7a16c667c01852ab07c3e68391d9604f320a13cae3ea5d1ff3b118f56616346ec129da0bae8a7"

-- Device-mapper multipath: multipathd and multipath set up and watch
-- multipath block devices (SAN, iSCSI, NVMe-oF), kpartx maps partitions,
-- mpathpersist manages SCSI persistent reservations, with their
-- libraries (QEMU's qemu-pr-helper links libmpathpersist), path checker
-- and prioritizer plugins, systemd units, udev rules and manual pages.
-- Built as Arch Linux builds it (configuration in /etc/multipath.conf,
-- state in /etc/multipath, libraries in /usr/lib, no fortify override).
-- Upstream's unit tests (cmocka) run in test(); Arch Linux does not run
-- them. Those that use the machine's devices, kernel or clock are reported,
-- not fatal.

metadata({
	name = "multipath-tools",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Multipath tools for Linux (including kpartx)",
	website = "https://github.com/opensvc/multipath-tools",
	git = "https://github.com/opensvc/multipath-tools",
	license = "GPL-2.0-or-later AND GPL-3.0-or-later AND LGPL-2.0-or-later AND LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Christophe Varoqui and the multipath-tools contributors",
		website = "https://github.com/opensvc/multipath-tools",
	},
	bins = { "kpartx", "mpathpersist", "multipath", "multipathc", "multipathd" },
	provides = { "libmpathcmd.so", "libmpathpersist.so", "libmpathutil.so", "libmpathvalid.so", "libmultipath.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "multipath", "kpartx" },
		libs = { "libmpathpersist.so.0", "libmultipath.so.0" },
		hints = { dnf = "device-mapper-multipath", pacman = "multipath-tools", apt = "multipath-tools" },
	},
	tags = { "c", "storage", "device-mapper", "multipath", "system" },
	sources = {
		{
			url = "https://github.com/opensvc/multipath-tools/archive/" .. version .. ".tar.gz",
			name = "multipath-tools-" .. version .. ".tar.gz",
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
					"zoi:@core/json-c",
					"zoi:@core/libaio",
					"zoi:@core/liburcu",
					"zoi:@core/lvm2:device-mapper",
					"zoi:@core/make",
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
					"zoi:@core/systemd",
					"zoi:@core/util-linux:libs",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glibc",
			"zoi:@core/json-c",
			"zoi:@core/libaio",
			"zoi:@core/liburcu",
			"zoi:@core/lvm2:device-mapper",
			"zoi:@core/systemd:libs",
			"zoi:@core/util-linux:libs",
		},
	},
	test = {
		required = {
			"zoi:@core/cmocka",
		},
	},
})

service({
	units = {
		systemd = { "multipathd.service" },
	},
})

local src = "multipath-tools-" .. version
-- Arch Linux's make options.
local make_opts = [[prefix=/usr/ bindir=/usr/bin etc_prefix= ]]
	.. [[configfile=/etc/multipath.conf statedir=/etc/multipath LIB=lib]]

function build()
	sh.run([[make -C "$SRC" $OPTS FORTIFY_OPT=]], { SRC = src, OPTS = make_opts })
end

function package()
	sh.run(
		[[
		make -j1 -C "$SRC" $OPTS DESTDIR="$ROOT" install
		install -Dm644 "$SRC"/README* -t "$ROOT/usr/share/doc/multipath-tools"
	]],
		{ SRC = src, OPTS = make_opts }
	)
	zlicense(src .. "/COPYING")
	for _, f in ipairs({ "GPL-2.0", "GPL-3.0", "LGPL-2.0", "LGPL-2.1" }) do
		zlicense(src .. "/LICENSES/" .. f, f)
	end
end

function test()
	-- Upstream's unit tests; then the staged tools
	-- and a program built against the staged libmpathpersist.
	sh.run(
		[[
		# The tests replace functions with the linker's --wrap, which
		# link-time optimisation bypasses for functions in an object file of
		# the same link: the real ones ran, and valid-test hung. The objects
		# hold ordinary code too, so only the tests' link goes without it.
		export LDFLAGS="${LDFLAGS:-} -fno-lto"
		timeout 10m make -C "$SRC" $OPTS test-progs
		for t in uevent parser util hwtable blacklist unaligned vpd pgpolicy alias directio valid \
			mpathvalid strbuf sysfs features cli mapinfo shared_ptr; do
			timeout 2m make -C "$SRC/tests" $OPTS "$t.out"
		done
		# These use the machine: block devices in /sys, /dev/mapper/control,
		# memfd_create and the clock.
		for t in devt dmevents gpt runner-test; do
			timeout 3m make -C "$SRC/tests" $OPTS "$t.out" || echo "multipath-tools: $t failed (not fatal)"
		done
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		for b in kpartx mpathpersist multipath multipathd; do
			test -x "$ROOT/usr/bin/$b"
		done
		"$ROOT/usr/bin/multipath" -h 2>&1 | grep -q 'multipath-tools'
		ls "$ROOT"/usr/lib/multipath/libcheck*.so >/dev/null
		ls "$ROOT"/usr/share/man/man8/multipath.8* >/dev/null
		w="$(mktemp -d "$PWD/mpath-test.XXXXXX")"
		cat > "$w/t.c" <<'C'
#include <stdio.h>
#include <mpath_persist.h>
int main(void)
{
	return mpath_lib_init() != NULL ? 0 : 1;
}
C
		gcc -I"$ROOT/usr/include" "$w/t.c" -o "$w/t" -L"$ROOT/usr/lib" -lmpathpersist -lmultipath
		test -x "$w/t"
		rm -rf "$w"
	]],
		{ SRC = src, OPTS = make_opts }
	)
	return true
end
