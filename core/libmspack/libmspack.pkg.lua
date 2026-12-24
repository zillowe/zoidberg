local version = ZOI.VERSION or "0.12alpha"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
local sha512 =
	"43fc35acc2b7fa26509618a23cebeeb4605522f1f331b8af3064c5de183509495dac4968ac8c42aec0ea31f6c7d00610cdb1ae81aadf4a4dceb6efbeac1901f8"
-- Upstream's own release tarball (unsigned). Arch Linux and Gentoo build
-- the archive of the repository's `v1.12` tag instead, which is cabextract's
-- release tag and holds this same libmspack 0.12alpha; neither publishes a
-- sha512 for the tarball, so the hash was computed from the downloaded file.

-- As Arch Linux builds it, with upstream's tests (the tarball ships their
-- sample files).

metadata({
	name = "libmspack",
	repo = "core",
	version = version,
	revision = "2",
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
	sources = {
		{
			url = "https://www.cabextract.org.uk/libmspack/libmspack-" .. version .. ".tar.gz",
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

local src = "libmspack-" .. version

function prepare()
	-- The tarball carries libtool archives left over from upstream's own
	-- build; the build makes its own.
	once.run("prepared", function()
		sh.run([[rm -f "$SRC"/*.la]], { SRC = src })
	end)
end

function build()
	-- Arch Linux's options (Arch runs autoreconf on its git checkout; the
	-- release tarball ships its configure), and --as-needed linking.
	autotools.configure(src, {
		"--sysconfdir=/etc",
		"--localstatedir=/var",
		"--disable-static",
	})
	autotools.as_needed(src)
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run([[find "$ROOT/usr/lib" -name '*.la' -delete]])
	zlicense(src .. "/COPYING.LIB")
	zdoc(src .. "/README")
	zdoc(src .. "/NEWS")
end

function test()
	-- Upstream's tests (CAB, CHM and KWAJ decompression against sample
	-- files, many of them malformed), as Arch Linux runs them; then the
	-- staged library and header.
	-- The tests' path is a macro, in which GCC would turn the "linux" of the
	-- build directory's name into 1.
	autotools.check(src, { "CPPFLAGS=-Ulinux -Uunix" })
	sh.run([[
		test -e "$ROOT/usr/lib/libmspack.so.0"
		test -f "$ROOT/usr/include/mspack.h"
		test -f "$ROOT/usr/lib/pkgconfig/libmspack.pc"
	]])
	return true
end
