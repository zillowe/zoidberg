local version = ZOI.VERSION or "7.3"
-- The kernel.org tarball, as Arch Linux uses it; the same file and hash as
-- the base tarball core/linux builds from.
local sha512 =
	"14b99ea7cc2adc0798a183ac5f3e184587f2496c3b2d1d53b625574389891c69e8be375b5d03875fe859b09ac9314aa15da604087274ba815671135bd6a0e590"
-- Greg Kroah-Hartman signs the kernel.org tarballs (one of the keys Arch
-- Linux lists).
local signing_key = "647F28654894E3BD457199BE38DBBDC86092693E"

metadata({
	name = "linux-api-headers",
	repo = "core",
	version = version,
	revision = "1",
	description = "Kernel headers sanitized for use in userspace",
	website = "https://www.kernel.org",
	-- The userspace API headers carry the syscall exception (Arch Linux
	-- lists GPL-2.0-only).
	license = "GPL-2.0-only WITH Linux-syscall-note",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Linus Torvalds and Linux Kernel Contributors",
		website = "https://kernel.org",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "c", "headers", "kernel", "linux" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/rsync",
					"zoi:@core/xz",
				},
			},
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	cmd(
		[[
		fetch() {
			for base in \
				"https://cdn.kernel.org/pub/linux/kernel/v${VER%%.*}.x" \
				"https://mirrors.edge.kernel.org/pub/linux/kernel/v${VER%%.*}.x" \
				"https://www.kernel.org/pub/linux/kernel/v${VER%%.*}.x"; do
				curl -sSfL --retry 3 --retry-all-errors "$base/$1" -o "$1" && return 0
			done
			return 1
		}
		fetch "linux-$VER.tar.xz"
		fetch "linux-$VER.tar.sign"
		echo "$SHA512  linux-$VER.tar.xz" | sha512sum -c -
		# kernel.org signs the uncompressed tar.
		xz -dk "linux-$VER.tar.xz"
	]],
		opts
	)
	local tar = "linux-" .. version .. ".tar"
	local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key .. ".asc"
	if not verifySignature(tar, tar .. ".sign", key) then
		error("bad upstream signature on " .. tar .. ".xz")
	end
	cmd(
		[[
		tar -xf "linux-$VER.tar"
		rm -f "linux-$VER.tar"
	]],
		opts
	)
end

function build()
	-- As Arch Linux: a clean tree, then headers_install in package().
	cmd([[make -C "linux-$VER" mrproper]], opts)
end

function package()
	cmd([[make -C "linux-$VER" INSTALL_HDR_PATH="$ROOT/usr" headers_install]], opts)

	local src = "linux-" .. version
	zlicense(src .. "/COPYING")
	zlicense(src .. "/LICENSES/preferred/GPL-2.0")
	zlicense(src .. "/LICENSES/exceptions/Linux-syscall-note")
end

function test()
	cmd(
		[[
		test -f "$ROOT/usr/include/linux/version.h"
		test -f "$ROOT/usr/include/asm/unistd.h"
	]],
		opts
	)
	return true
end
