local version = ZOI.VERSION or "4.21.0"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
local sha512 =
	"6a581c4c072b168bf29a0dec7e59a9329a798e392b7d1033791d0e3166a5d1164e2a7065373a84018d500a01563657900c318b1fd437c227c3174b754f9998d3"
-- Release signing key (Simon Josefsson), from upstream's published keys.
local signing_key = "B1D2BD1375BECB784CF4F8C4D73CF638C53C06BE"

-- As Arch Linux builds it, with upstream's test suite and the
-- documentation: the manual pages and Info manual (prebuilt in the
-- tarball) and the gtk-doc API reference, which is regenerated here with
-- gtk-doc (Arch installs the tarball's prebuilt copy).

metadata({
	name = "libtasn1",
	repo = "core",
	version = version,
	revision = "4",
	debug = { sub_package = true },
	description = "The ASN.1 library used in GnuTLS",
	website = "https://www.gnu.org/software/libtasn1/",
	-- The manual (Info) is GFDL, as Arch Linux lists it.
	license = "GPL-3.0-or-later AND LGPL-2.1-or-later AND GFDL-1.3-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Free Software Foundation",
		website = "https://www.fsf.org",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libtasn1.so.6" },
		hints = { dnf = "libtasn1", pacman = "libtasn1" },
	},
	tags = { "c", "library", "asn1", "crypto" },
	sources = {
		{
			url = {
				"https://ftpmirror.gnu.org/gnu/libtasn1/libtasn1-" .. version .. ".tar.gz",
				"https://mirrors.kernel.org/gnu/libtasn1/libtasn1-" .. version .. ".tar.gz",
				"https://ftp.gnu.org/gnu/libtasn1/libtasn1-" .. version .. ".tar.gz",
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

local src = "libtasn1-" .. version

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
	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.LESSERv2")
end

function test()
	-- Upstream's test suite (DER encoding and decoding, many malformed
	-- inputs), as Arch Linux runs it; then the staged tools compile an
	-- ASN.1 module and DER-encode a value with it.
	autotools.check(src)
	sh.run([[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		B="$ROOT/usr/bin"
		w="$(mktemp -d "$PWD/libtasn1-test.XXXXXX")"
		cd "$w"
		cat > zoi.asn <<'ASN'
Zoi DEFINITIONS IMPLICIT TAGS ::= BEGIN
Point ::= SEQUENCE { x INTEGER, y INTEGER }
END
ASN
		"$B/asn1Parser" -o zoi_asn1_tab.c zoi.asn
		grep -q 'Point' zoi_asn1_tab.c
		printf 'p Zoi.Point\nx 1\ny 2\n' > point.asg
		"$B/asn1Coding" -o point.der zoi.asn point.asg
		test "$(od -An -tx1 point.der | tr -d ' \n')" = 3006020101020102
		ls "$ROOT"/usr/share/man/man1/asn1Parser.1* >/dev/null
		test -s "$ROOT/usr/share/gtk-doc/html/libtasn1/index.html"
		cd - >/dev/null
		rm -rf "$w"
	]])
	return true
end
