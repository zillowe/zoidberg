local version = ZOI.VERSION or "34.4"
local sha512 = "1ae7293482f2a2930e87480111a4f8dce54635c3ce1cab656eacd68d9e2d196d118cf34af267b7a290097633424a745e0c5fb88759887be4bf99136d3203eb46"
-- Release signing key (Lucas De Marchi), matching Arch Linux's validpgpkeys.
local signing_key = "EAB33C9690013C733916AC839BA2A5A630CBEA53"

metadata({
	name = "kmod",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Linux kernel module management tools and library (modprobe, lsmod, depmod)",
	website = "https://git.kernel.org/pub/scm/utils/kernel/kmod/kmod.git",
	license = "LGPL-2.1-or-later AND GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Lucas De Marchi and others",
		website = "https://git.kernel.org/pub/scm/utils/kernel/kmod/kmod.git",
	},
	bins = {
		"depmod",
		"insmod",
		"kmod",
		"lsmod",
		"modinfo",
		"modprobe",
		"rmmod",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libkmod.so.2" },
		hints = { dnf = "kmod-libs", pacman = "kmod" },
	},
	tags = { "c", "library", "cli", "kernel", "modules" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/diffutils",
					"zoi:@core/gcc",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/openssl",
					"zoi:@core/pkgconf",
					"zoi:@core/scdoc",
					"zoi:@core/xz",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/openssl",
			"zoi:@core/xz",
			"zoi:@core/zlib",
			"zoi:@core/zstd",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	local tarball = "kmod-" .. version .. ".tar.xz"
	cmd(
		[[
		fetch() {
			for base in \
				"https://www.kernel.org/pub/linux/utils/kernel/kmod" \
				"https://mirrors.kernel.org/pub/linux/utils/kernel/kmod"; do
				curl -sSfL --retry 3 --retry-all-errors "$base/$1" -o "$1" && return 0
			done
			return 1
		}
		fetch "kmod-$VER.tar.xz"
		fetch "kmod-$VER.tar.sign"
		echo "$SHA512  kmod-$VER.tar.xz" | sha512sum -c -
		# kernel.org signs the uncompressed tar.
		xz -dk "kmod-$VER.tar.xz"
	]],
		opts
	)
	local tar = tarball:gsub("%.xz$", "")
	local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key .. ".asc"
	if not verifySignature(tar, tar .. ".sign", key) then
		error("bad upstream signature on " .. tarball)
	end
	cmd([[tar -xf "kmod-$VER.tar.xz"]], opts)
end

function build()
	cmd(
		[[
		# The tools in /usr/bin, as Arch Linux (arch-meson) builds: /usr/sbin
		# is a link to it (core/filesystem).
		meson setup "kmod-$VER" build \
			--prefix=/usr \
			--sbindir=bin \
			--buildtype=release \
			-Dbuild-tests=false \
			-Dmanpages=true \
			-Dopenssl=enabled \
			-Dxz=enabled \
			-Dzlib=enabled \
			-Dzstd=enabled

		meson compile -C build -j"$(nproc)"
	]],
		opts
	)
end

function package()
	cmd(
		[[
		mkdir -p "$ROOT"/etc/depmod.d "$ROOT"/etc/modprobe.d "$ROOT"/usr/lib/depmod.d "$ROOT"/usr/lib/modprobe.d

		DESTDIR="$ROOT" meson install -C build

		install -m644 "${PKGLUADIR}/files/depmod-search.conf" "$ROOT/usr/lib/depmod.d/search.conf"
	]],
		opts
	)

	zcp("${pkgluadir}/hooks/depmod.hook.yaml", "${pkgstore}/hooks/kmod-depmod.hook.yaml")

	-- libkmod is LGPL-2.1 (COPYING), the tools are GPL-2.0 (tools/COPYING).
	zlicense("kmod-" .. version .. "/COPYING")
	zlicense("kmod-" .. version .. "/tools/COPYING", "COPYING.tools")
end

function test()
	cmd(
		[[
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/kmod" --version
		for tool in depmod insmod lsmod modinfo modprobe rmmod; do
			test -L "$ROOT/usr/bin/$tool"
		done
		test ! -e "$ROOT/usr/sbin"
	]],
		{ check = true }
	)
	return true
end
