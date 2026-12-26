local version = ZOI.VERSION or "1.32"
-- Upstream's release tarball, checked against its signature (1.32 is signed
-- by Kir Kolyshkin; Giuseppe Scrivano signs others: both keys are the ones
-- Arch Linux lists). The hash matches Fedora's sources (sha512).
local sha512 =
	"0dc98df2a72939bc2bafd60930945948895e14a969ccc62020ee1acb43ee2adb210de4fa5c1cebff0dc76576ebefff1f5da8695652c1c67fb385b18767055fe6"
local signing_keys = {
	"AC404C1C0BF735C63FF4D562263D6DF2E163E1EA",
	"C2428CD75720FACDCF76B6EA17DE5ECB75A1100E",
}

-- crun, the OCI runtime podman starts containers with, as Arch Linux builds
-- it: shared libcrun, systemd cgroups, seccomp, capabilities, eBPF device
-- rules, CRIU checkpoint and restore, BLAKE3 from @main/libblake3 and the
-- Python bindings. Left off: krun (libkrun and libkrunfw, a KVM microVM
-- runtime, are not packaged) and the WebAssembly handlers (wasmedge,
-- wasmtime, wasmer and WAMR are not packaged; Arch Linux leaves them off
-- too). AppArmor profiles are applied by crun itself (no library needed);
-- SELinux support is compiled in but unused on Parlex.

metadata({
	name = "crun",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A fast and lightweight fully featured OCI runtime and C library for running containers",
	website = "https://github.com/containers/crun",
	git = "https://github.com/containers/crun",
	-- The crun program is GPL-2.0-or-later, libcrun LGPL-2.1-or-later.
	license = "GPL-2.0-or-later AND LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Giuseppe Scrivano and the crun contributors",
		website = "https://github.com/containers/crun",
	},
	bins = { "crun" },
	provides = { "oci-runtime", "libcrun.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "crun" },
		hints = { dnf = "crun", pacman = "crun", apt = "crun" },
	},
	tags = { "c", "containers", "oci", "runtime" },
	sources = {
		{
			url = "https://github.com/containers/crun/releases/download/"
				.. version
				.. "/crun-"
				.. version
				.. ".tar.zst",
			sha512 = sha512,
			sig = ".asc",
			keys = signing_keys,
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
					"zoi:@core/libcap",
					"zoi:@core/libseccomp",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/systemd",
					"zoi:@main/criu:dev",
					"zoi:@main/go-md2man",
					"zoi:@main/libblake3:dev",
					-- criu.h includes its header
					"zoi:@main/protobuf-c:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/json-c",
			"zoi:@core/libcap",
			"zoi:@core/libseccomp",
			"zoi:@core/systemd:libs",
			"zoi:@main/criu:libs",
			"zoi:@main/libblake3",
		},
		optional = {
			"zoi:@core/python: the python_crun module",
		},
	},
})

local src = "crun-" .. version
-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { SRC = src, VER = version } }

function build()
	-- Arch Linux's options (Arch builds the signed tag and so runs
	-- autogen.sh; the release tarball ships configure), without libkrun.
	cmd(
		[[
		cd "$SRC"
		./configure \
			--prefix=/usr \
			--enable-shared \
			--disable-static \
			--disable-embedded-blake3 \
			--enable-criu \
			--with-python-bindings
		sed -i -e 's/ -shared / -Wl,-O1,--as-needed\0/g' libtool
		make -j"$(nproc)"
	]],
		opts
	)
end

function package()
	cmd(
		[[
		make -C "$SRC" DESTDIR="$ROOT" install
		find "$ROOT" -name '*.la' -delete
	]],
		opts
	)
	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.libcrun")
end

function test()
	-- Upstream's tests create containers (root, cgroups); the staged
	-- runtime lists the features it was built with, and reports an empty
	-- container list from a state directory of its own.
	cmd(
		[[
		c="$ROOT/usr/bin/crun"
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$c" --version > v.txt
		grep -qF "crun version $VER" v.txt
		for f in +SYSTEMD +CAP +SECCOMP +EBPF +CRIU +APPARMOR +JSON_C; do
			grep -qF -- "$f" v.txt || { echo "crun lacks $f" >&2; exit 1; }
		done
		readelf -d "$c" | grep -q 'libcrun\.so'
		d="$(mktemp -d "$PWD/crun-root.XXXXXX")"
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$c" --root "$d" list
		rm -rf "$d" v.txt
		test -s "$ROOT/usr/share/man/man1/crun.1"
	]],
		opts
	)
	return true
end
