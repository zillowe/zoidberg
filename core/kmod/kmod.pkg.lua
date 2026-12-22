local version = ZOI.VERSION or "34.4"
local meson = REQUIRE("meson")
local sh = REQUIRE("sh")
local sha512 =
	"1ae7293482f2a2930e87480111a4f8dce54635c3ce1cab656eacd68d9e2d196d118cf34af267b7a290097633424a745e0c5fb88759887be4bf99136d3203eb46"
-- Release signing key (Lucas De Marchi), matching Arch Linux's validpgpkeys.
local signing_key = "EAB33C9690013C733916AC839BA2A5A630CBEA53"

-- As Arch Linux builds it, with upstream's test suite, which builds dummy
-- kernel modules against an installed kernel's headers (Arch's
-- checkdepends linux-headers) and never loads them.

metadata({
	name = "kmod",
	repo = "core",
	version = version,
	revision = "3",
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
	sources = {
		{
			url = {
				"https://www.kernel.org/pub/linux/utils/kernel/kmod/kmod-" .. version .. ".tar.xz",
				"https://mirrors.kernel.org/pub/linux/utils/kernel/kmod/kmod-" .. version .. ".tar.xz",
			},
			sha512 = sha512,
			sig = {
				"https://www.kernel.org/pub/linux/utils/kernel/kmod/kmod-" .. version .. ".tar.sign",
				"https://mirrors.kernel.org/pub/linux/utils/kernel/kmod/kmod-" .. version .. ".tar.sign",
			},
			sig_decompressed = true,
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/diffutils",
					"zoi:@core/elfutils:libelf",
					"zoi:@core/gcc",
					-- the test suite's dummy modules (Arch's checkdepends)
					"zoi:@core/linux:headers",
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

local src = "kmod-" .. version

function build()
	-- Arch Linux's options (arch-meson: the tools in /usr/bin, /usr/sbin
	-- being a link to it from core/filesystem), with the test suite. The
	-- recipe used meson's release build type, whose -O3 replaced the
	-- registry's flags; the meson module's plain type keeps them.
	meson.setup(src, "build", {
		"-Dbuild-tests=true",
		"-Dmanpages=true",
		"-Dopenssl=enabled",
		"-Dxz=enabled",
		"-Dzlib=enabled",
		"-Dzstd=enabled",
	})
	-- The test suite's modules build against the installed headers, not
	-- the running kernel's (`uname -r`, which the CI machine's kernel
	-- decides).
	sh.run([[
		KDIR="$(ls -d /usr/lib/modules/*/build | head -1)"
		test -d "$KDIR"
		export KDIR
		meson compile -C build -j"$(nproc)"
	]])
end

function package()
	meson.install("build")
	sh.run(
		[[
		mkdir -p "$ROOT"/etc/depmod.d "$ROOT"/etc/modprobe.d "$ROOT"/usr/lib/depmod.d "$ROOT"/usr/lib/modprobe.d

		install -m644 "${PKGLUADIR}/files/depmod-search.conf" "$ROOT/usr/lib/depmod.d/search.conf"
	]]
	)

	zcp("${pkgluadir}/hooks/depmod.hook.yaml", "${pkgstore}/hooks/kmod-depmod.hook.yaml")

	-- libkmod is LGPL-2.1 (COPYING), the tools are GPL-2.0 (tools/COPYING).
	zlicense(src .. "/COPYING")
	zlicense(src .. "/tools/COPYING", "COPYING.tools")
end

function test()
	-- Upstream's test suite, as Arch Linux runs it (in a fake root with
	-- its system calls intercepted, so nothing reaches the kernel); then
	-- the staged tools: the links to kmod, and modinfo reading a module.
	-- The tests build their modules against the kernel headers in the build
	-- environment, not those of the kernel the build machine runs.
	sh.run([[
		KDIR="$(ls -d /usr/lib/modules/*/build | head -1)"
		export KDIR
		meson test -C build --print-errorlogs
	]])
	sh.run([[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		"$ROOT/usr/bin/kmod" --version | grep -q '+ZSTD +XZ +ZLIB +LIBCRYPTO'
		for tool in depmod insmod lsmod modinfo modprobe rmmod; do
			test "$(readlink "$ROOT/usr/bin/$tool")" = kmod
		done
		test ! -e "$ROOT/usr/sbin"
		m="$(find build/testsuite/module-playground -name 'mod-simple.ko' | head -1)"
		"$ROOT/usr/bin/modinfo" -F license "$m" | grep -q GPL
	]])
	return true
end
