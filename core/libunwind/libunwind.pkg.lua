local version = ZOI.VERSION or "1.8.3"
local sha512 = "732c9b74635cf4e65bc90fd5b9a4b90fe5968c7fcce6cc704295038f0d41b848f78a59d725e813072e78df72ff8fc77001096abdfb9ef1c73e3bd82433987679"
-- The hash matches Gentoo's Manifest and Alpine Linux's APKBUILD.
-- Release signing key (Stephen M. Webb, a libunwind maintainer); listed as a valid key by Arch Linux.
local signing_keys = {
	"42FA3D4C00D0AA116C3F45DAA4CCF616E0FF69D2", -- Stephen M. Webb, a libunwind maintainer
}

metadata({
	name = "libunwind",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Portable and efficient C programming interface (API) to determine the call-chain of a program",
	website = "https://www.nongnu.org/libunwind/",
	git = "https://github.com/libunwind/libunwind",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The libunwind developers",
		website = "https://github.com/libunwind/libunwind",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	provides = { "libunwind.so", "libunwind-coredump.so", "libunwind-ptrace.so", "libunwind-setjmp.so", "libunwind-x86_64.so" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"pacman:autoconf",
					"pacman:automake",
					"pacman:curl",
					"pacman:gcc",
					"pacman:libtool",
					"pacman:make",
					"pacman:patch",
					"pacman:xz",
					"pacman:zlib",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/xz",
			"zoi:@core/zlib",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512, TOP = "libunwind-" .. version } }

function prepare()
	local tarball = "libunwind-" .. version .. ".tar.gz"
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors "https://github.com/libunwind/libunwind/releases/download/v$VER/libunwind-$VER.tar.gz" -o "libunwind-$VER.tar.gz"
		curl -sSfL --retry 3 --retry-all-errors "https://github.com/libunwind/libunwind/releases/download/v$VER/libunwind-$VER.tar.gz.asc" -o "libunwind-$VER.tar.gz.asc"
		echo "$SHA512  libunwind-$VER.tar.gz" | sha512sum -c -
	]],
		opts
	)
	local verified = false
	for _, fpr in ipairs(signing_keys) do
		local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. fpr .. ".asc"
		if verifySignature(tarball, tarball .. ".asc", key) then
			verified = true
			break
		end
	end
	if not verified then
		error("bad upstream signature on " .. tarball)
	end
	cmd(
		[[
		tar -xf "libunwind-$VER.tar.gz"
		# Upstream patches, from patches/.
		patch -d "$TOP" -Np1 -i "$PKGLUADIR/patches/0001-fix-build-with-gcc-15.patch"
		(cd "$TOP" && autoreconf -fvi)
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "$TOP"
		# As Arch Linux, without the LaTeX-made documentation.
		./configure --prefix=/usr --sysconfdir=/etc --localstatedir=/var --disable-documentation --disable-static
		sed -i -e 's/ -shared / -Wl,-O1,--as-needed\0/g' libtool
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "$TOP"
		make DESTDIR="$ROOT" install
		rm -rf "$ROOT/usr/libexec"
		rm -f "$ROOT"/usr/lib/*.la
	]],
		opts
	)
	zlicense("libunwind-" .. version .. "/COPYING")
end

function test()
	cmd(
		[[
		test -e "$ROOT/usr/lib/libunwind.so"
	]],
		opts
	)
	return true
end
