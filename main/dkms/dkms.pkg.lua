local version = ZOI.VERSION or "3.5.1"
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag; the hash matches Gentoo's Manifest.
-- Upstream signs neither.
local sha512 =
	"29d87d7dc7f6a96d4a572700648e351cf3c5b7186a3c46aca97f373f25bc24fa7c17708390b6092d172b733beeab249a2906eddac5c59ac98f774054470ea0b6"

-- DKMS, which builds kernel modules from source for each installed kernel, as
-- Arch Linux builds it. Parlex's own drivers (nvidia-open, virtualbox-host,
-- zfs) are built with the kernel and need none of this: it is for modules
-- users bring themselves. A transaction hook (hooks/) builds them again when
-- a kernel or its headers change, before Zoi builds the initramfs.

metadata({
	name = "dkms",
	repo = "main",
	version = version,
	revision = "1",
	description = "Dynamic Kernel Module Support: builds out-of-tree modules for every kernel",
	website = "https://github.com/dkms-project/dkms",
	git = "https://github.com/dkms-project/dkms",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Dell and the DKMS contributors",
		website = "https://github.com/dkms-project/dkms",
	},
	bins = { "dkms" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		commands = { "dkms" },
		hints = { dnf = "dkms", pacman = "dkms", apt = "dkms" },
	},
	tags = { "bash", "kernel", "modules", "drivers", "build-tool" },
	sources = {
		{
			url = "https://github.com/dkms-project/dkms/archive/v" .. version .. "/dkms-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/coreutils",
					"zoi:@core/make",
					"zoi:@core/sed",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/linux:headers",
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/coreutils",
			"zoi:@core/diffutils",
			"zoi:@core/findutils",
			"zoi:@core/gawk",
			"zoi:@core/gcc",
			"zoi:@core/grep",
			"zoi:@core/kmod",
			"zoi:@core/make",
			"zoi:@core/openssl",
			"zoi:@core/patch",
			"zoi:@core/sed",
			"zoi:@core/zstd",
		},
		optional = {
			"zoi:@core/linux/hardened:headers: to build modules for the hardened kernel",
			"zoi:@core/linux:headers: to build modules for the Parlex kernel",
		},
	},
})

local src = "dkms-" .. version

function prepare()
	-- As on Arch Linux, modules go to /usr/lib/modules/<kernel>/updates/dkms,
	-- which depmod prefers. On a distribution it does not know, DKMS
	-- replaces the kernel package's own files.
	sh.run(
		[[
		cd "$SRC"
		sed -i '/^override_dest_module_location()/,/^}/s/^    arch\*)$/    arch* | zoios*)/' dkms.in
		grep -qF 'arch* | zoios*)' dkms.in
	]],
		{ SRC = src }
	)
end

function package()
	-- As Arch Linux: without the hooks for other distributions' kernel
	-- packages, which hooks/dkms.hook.yaml replaces.
	sh.run(
		[[
		make -C "$SRC" DESTDIR="$ROOT" SBIN=/usr/bin MODDIR=/usr/lib/modules install
		install -Dm644 "$PKGLUADIR/files/parlex.conf" -t "$ROOT/etc/dkms/framework.conf.d"
	]],
		{ SRC = src }
	)
	zcp("${pkgluadir}/hooks/dkms.hook.yaml", "${pkgstore}/hooks/dkms.hook.yaml")
	zlicense(src .. "/COPYING")
end

function test()
	-- A small module is added, built for the Parlex kernel and installed,
	-- in directories of its own.
	sh.run(
		[[
		w="$(mktemp -d "$PWD/dkms-test.XXXXXX")"
		mkdir -p "$w/src/zoitest-1.0" "$w/tree" "$w/modules" "$w/tmp"
		cat > "$w/src/zoitest-1.0/dkms.conf" <<'EOF'
PACKAGE_NAME="zoitest"
PACKAGE_VERSION="1.0"
BUILT_MODULE_NAME[0]="zoitest"
DEST_MODULE_LOCATION[0]="/kernel/drivers/misc"
AUTOINSTALL="yes"
EOF
		echo 'obj-m := zoitest.o' > "$w/src/zoitest-1.0/Makefile"
		cat > "$w/src/zoitest-1.0/zoitest.c" <<'EOF'
#include <linux/module.h>
static int __init zoitest_init(void) { return 0; }
module_init(zoitest_init);
MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("DKMS test");
EOF
		for build in "${KERNELS:-/usr/lib/modules}"/*/build; do kdir="$build"; done
		kver="$(cat "$kdir/version" 2>/dev/null || basename "$(dirname "$kdir")")"
		d() { bash "$ROOT/usr/bin/dkms" "$@" --dkmstree "$w/tree" --sourcetree "$w/src" --installtree "$w/modules"; }
		d add zoitest/1.0
		d build zoitest/1.0 -k "$kver" --kernelsourcedir "$kdir" ||
			{ cat "$w"/tree/zoitest/1.0/build/make.log; exit 1; }
		d status | tee "$w/status"
		grep -q "zoitest/1.0, $kver, .*: built" "$w/status"
		modinfo -F vermagic "$(find "$w/tree/zoitest/1.0/$kver" -name 'zoitest.ko*')" | grep -qF "$kver "
		grep -q '^post_transaction=' "$ROOT/etc/dkms/framework.conf.d/parlex.conf"
		# Installed where ZoiOS's modules go. DKMS asks for root, even here.
		if [ "$(id -u)" != 0 ]; then
			rm -rf "$w"
			exit 0
		fi
		mkdir -p "$w/modules/$kver"
		sed 's/"$running_distribution" in/zoios in/' "$ROOT/usr/bin/dkms" > "$w/dkms"
		bash "$w/dkms" install zoitest/1.0 -k "$kver" --kernelsourcedir "$kdir" --no-depmod \
			--dkmstree "$w/tree" --sourcetree "$w/src" --installtree "$w/modules"
		ls "$w/modules/$kver/updates/dkms"/zoitest.ko*
		rm -rf "$w"
	]],
		{ SRC = src }
	)
	return true
end
