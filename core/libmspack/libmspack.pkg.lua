local version = ZOI.VERSION or "0.12alpha"
local sha512 =
	"43fc35acc2b7fa26509618a23cebeeb4605522f1f331b8af3064c5de183509495dac4968ac8c42aec0ea31f6c7d00610cdb1ae81aadf4a4dceb6efbeac1901f8"
-- Upstream's own release tarball (unsigned). Arch Linux and Gentoo build
-- the archive of the repository's `v1.12` tag instead, which is cabextract's
-- release tag and holds this same libmspack 0.12alpha; neither publishes a
-- sha512 for the tarball, so the hash was computed from the downloaded file.

metadata({
	name = "libmspack",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library for Microsoft compression formats",
	website = "https://www.cabextract.org.uk/libmspack/",
	git = "https://github.com/kyz/libmspack",
	license = "LGPL-2.1-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Stuart Caie",
		website = "https://www.cabextract.org.uk/libmspack/",
	},
	provides = { "libmspack.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		libs = { "libmspack.so.0" },
		hints = { dnf = "libmspack", pacman = "libmspack" },
		private = true,
	},
	tags = { "c", "library", "compression", "cab" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/gzip",
					"zoi:@core/make",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://www.cabextract.org.uk/libmspack/libmspack-$VER.tar.gz" \
			-o "libmspack-$VER.tar.gz"
		echo "$SHA512  libmspack-$VER.tar.gz" | sha512sum -c -
		tar -xf "libmspack-$VER.tar.gz"
		# The tarball carries libtool archives left over from upstream's own
		# build; the build makes its own.
		rm -f "libmspack-$VER"/*.la
	]],
		opts
	)
end

function build()
	-- Options as Arch Linux (which runs autoreconf on its git checkout; the
	-- release tarball ships its configure).
	cmd(
		[[
		cd "libmspack-$VER"
		./configure \
			--prefix=/usr \
			--sysconfdir=/etc \
			--localstatedir=/var \
			--disable-static
		# As Arch Linux: prevent excessive overlinking due to libtool.
		sed -i -e 's/ -shared / -Wl,-O1,--as-needed\0/g' libtool
		make
		# Upstream's tests need sample cabinets the release tarball does not
		# ship, so they are not run (Arch Linux does not either).
	]],
		opts
	)
end

function package()
	cmd(
		[[
		make -C "libmspack-$VER" DESTDIR="$ROOT" install
		# Libtool archives are not shipped (as with Arch's !libtool).
		find "$ROOT/usr/lib" -name '*.la' -delete
	]],
		opts
	)
	zlicense("libmspack-" .. version .. "/COPYING.LIB")
	zdoc("libmspack-" .. version .. "/README")
	zdoc("libmspack-" .. version .. "/NEWS")
end

function test()
	cmd(
		[[
		test -e "$ROOT/usr/lib/libmspack.so"
		test -e "$ROOT/usr/lib/libmspack.so.0"
		test -f "$ROOT/usr/include/mspack.h"
		test -f "$ROOT/usr/lib/pkgconfig/libmspack.pc"
	]],
		opts
	)
	return true
end
