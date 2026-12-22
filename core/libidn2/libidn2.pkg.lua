local version = ZOI.VERSION or "2.3.8"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
local sha512 =
	"4d8427c0f115268132f7544e80a808c883ab1406338f6c529b1a586b016d57aedb0857f66166eb8d9f37d70efc9dccf907b673b43b17bcf258c8797db1e829ce"
-- Release signing key (Simon Josefsson), from upstream's published keys.
local signing_key = "B1D2BD1375BECB784CF4F8C4D73CF638C53C06BE"

-- As Arch Linux builds it, with upstream's test suite and the documentation:
-- the manual pages and Info manual (prebuilt in the tarball) and the
-- gtk-doc API reference, which is regenerated here with gtk-doc (Arch
-- installs the tarball's prebuilt copy). Arch's ruby-ronn-ng build
-- dependency is not needed: nothing in the release tarball runs ronn.

metadata({
	name = "libidn2",
	repo = "core",
	version = version,
	revision = "4",
	debug = { sub_package = true },
	description = "Free software implementation of IDNA2008, Punycode and TR46",
	website = "https://www.gnu.org/software/libidn/#libidn2",
	license = "(GPL-2.0-or-later OR LGPL-3.0-or-later) AND GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Simon Josefsson",
		website = "https://josefsson.org",
	},
	bins = { "idn2" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libidn2.so.0" },
		hints = { dnf = "libidn2", pacman = "libidn2" },
	},
	tags = { "c", "library", "idn", "unicode" },
	sources = {
		{
			url = {
				"https://ftpmirror.gnu.org/gnu/libidn/libidn2-" .. version .. ".tar.gz",
				"https://mirrors.kernel.org/gnu/libidn/libidn2-" .. version .. ".tar.gz",
				"https://ftp.gnu.org/gnu/libidn/libidn2-" .. version .. ".tar.gz",
			},
			sha512 = sha512,
			sig = ".sig",
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					-- The API reference (--enable-gtk-doc).
					"zoi:@core/gtk-doc",
					"zoi:@core/libunistring",
					"zoi:@core/make",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/libunistring",
		},
	},
})

local src = "libidn2-" .. version

function build()
	autotools.configure(src, { "--disable-static", "--enable-gtk-doc" })
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run([[
		find "$ROOT/usr/lib" -name '*.la' -delete
		rm -f "$ROOT/usr/share/info/dir"
	]])
	-- COPYING.unicode covers the Unicode data the IDNA tables derive from.
	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYINGv2")
	zlicense(src .. "/COPYING.LESSERv3")
	zlicense(src .. "/COPYING.unicode")
end

function test()
	-- Upstream's test suite (IDNA2008 and UTS #46 vectors), as Arch Linux
	-- runs it; then the staged idn2 converts a name both ways.
	autotools.check(src)
	sh.run(
		[[
		export LD_LIBRARY_PATH="$ROOT/usr/lib" LC_ALL=C.UTF-8
		i="$ROOT/usr/bin/idn2"
		"$i" --version | grep -qF "$VER"
		test "$(printf 'b\303\274cher.example' | "$i")" = xn--bcher-kva.example
		test "$("$i" -d xn--bcher-kva.example)" = "$(printf 'b\303\274cher.example')"
		ls "$ROOT"/usr/share/man/man1/idn2.1* >/dev/null
		ls "$ROOT"/usr/share/info/libidn2.info* >/dev/null
		test -s "$ROOT/usr/share/gtk-doc/html/libidn2/index.html"
	]],
		{ VER = version }
	)
	return true
end
