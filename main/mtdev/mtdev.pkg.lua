local version = ZOI.VERSION or "1.1.7"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha512sums. Upstream publishes no signature.
local sha512 =
	"e6174a38cf67a7f12a3b91e4e27bf74a18d6b40a956950ebb748b0ff87092333daa07e647b26038a5a533f8c48e845d649848e6ba99ea009ab87fd96ed188152"

-- As Arch Linux builds it: the library (no static one), its headers and the
-- mtdev-test tool.

metadata({
	name = "mtdev",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Translates kernel multi-touch events to the slotted type B protocol",
	website = "https://bitmath.org/code/mtdev/",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Henrik Rydberg",
		website = "https://bitmath.org/code/mtdev/",
	},
	bins = { "mtdev-test" },
	provides = { "libmtdev.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libmtdev.so.1" },
		hints = { dnf = "mtdev", pacman = "mtdev" },
	},
	tags = { "c", "library", "input", "multitouch" },
	sources = {
		{
			url = "https://bitmath.org/code/mtdev/mtdev-" .. version .. ".tar.bz2",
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
					"zoi:@core/linux-api-headers",
					"zoi:@core/make",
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

local src = "mtdev-" .. version

function build()
	autotools.configure(src, { "--disable-static" })
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run([[rm -f "$ROOT"/usr/lib/*.la]])
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's check (as Arch Linux's), then the staged library.
	sh.run(
		[[
		make -k -C "$SRC" check
		test -e "$ROOT/usr/lib/libmtdev.so.1"
		test -f "$ROOT/usr/include/mtdev.h"
		test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion mtdev)" = "$VER"
		test -x "$ROOT/usr/bin/mtdev-test"
	]],
		{ SRC = src, VER = version }
	)
	return true
end
