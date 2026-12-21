local version = ZOI.VERSION or "1.9.1"
local meson = REQUIRE("meson")
local sh = REQUIRE("sh")
-- No distribution publishes a sha512 of this tarball (Arch Linux pins the
-- GitHub tag archive by sha256 only; Gentoo stops at 1.8.0). The hash was
-- taken from upstream's tarball after its signature checked out with the key
-- below; the build checks both.
local sha512 =
	"5daf398a5cdab67802da8e93e36c8a8917abdbc18e9ba9f4f83c7282d4dd7f59bfb9b53e3e07a27b5959631479ec686032e6c4a8a54771add77cf0ed4ca7eef7"
-- Release signing key (Stephan Mueller, leancrypto 2024), from upstream's
-- https://leancrypto.org/about/smuellerDD-2024.asc; the same key Gentoo's
-- sec-keys/openpgp-keys-leancrypto pins. Arch Linux verifies no signature.
local signing_key = "342C4E3A39EA5F19909BE38AAE5D0DA3FD092353"

-- As Arch Linux builds it, with upstream's test suite as Arch runs it.

metadata({
	name = "leancrypto",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Lean cryptographic library usable for bare-metal environments",
	website = "https://leancrypto.org",
	git = "https://github.com/smuellerDD/leancrypto",
	-- LICENSE lets the user choose LICENSE.bsd (BSD-3-Clause) or
	-- LICENSE.gplv2 (GPLv2), and lists the licenses of the code leancrypto
	-- derives from (CC0-1.0, Apache-2.0, MIT and others). Arch Linux lists
	-- GPL-2.0-or-later, LicenseRef-BSDvariant and LicenseRef-leancrypto.
	license = "BSD-3-Clause OR GPL-2.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Stephan Mueller",
		website = "https://leancrypto.org",
	},
	-- The hash tools (sha256sum and the like) go to /usr/lib/leancrypto, as
	-- in Arch Linux, so they do not shadow coreutils.
	bins = {
		"lc_pkcs7_generator",
		"lc_x509_generator",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libleancrypto-fips.so.1.9", "libleancrypto.so.1.9" },
		hints = { pacman = "leancrypto" },
	},
	tags = { "c", "library", "crypto" },
	sources = {
		-- The release tarball (Arch Linux builds GitHub's archive of the tag).
		{
			url = "https://leancrypto.org/leancrypto/releases/leancrypto-" .. version .. "/leancrypto-" .. version .. ".tar.xz",
			sha512 = sha512,
			sig = ".asc",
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
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/tar",
					"zoi:@core/xz",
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

local src = "leancrypto-" .. version

function build()
	-- Arch Linux's options (arch-meson with upstream's defaults).
	meson.setup(src, "build")
	meson.compile("build")
end

function package()
	meson.install("build")
	zlicense(src .. "/LICENSE")
	zlicense(src .. "/LICENSE.bsd")
	zlicense(src .. "/LICENSE.gplv2")
end

function test()
	-- Upstream's test suite (known-answer and self tests of every
	-- algorithm, ML-KEM and ML-DSA included), as Arch Linux runs it, with
	-- longer timeouts for a loaded CI machine; then the staged sha256sum
	-- tool on the FIPS 180 "abc" vector. Not run: the benchmarks (the
	-- performance suite, most of an hour), and the exchange of signed
	-- messages with the openssl command, which the script skips without one
	-- (1.9.1 does not read the messages OpenSSL 4 writes).
	sh.run([[sed -i 's|^OPENSSL="/usr/bin/openssl"|OPENSSL="/nonexistent/openssl"|' "$SRC/apps/tests/siggen_tester.sh"
		grep -q '^OPENSSL="/nonexistent' "$SRC/apps/tests/siggen_tester.sh"]], { SRC = src })
	meson.test("build", { "--suite", "regression", "--timeout-multiplier", "4" })
	sh.run([[
		test -f "$ROOT/usr/lib/pkgconfig/leancrypto.pc"
		input="$(mktemp "$PWD/leancrypto-test.XXXXXX")"
		printf 'abc' > "$input"
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/lib/leancrypto/sha256sum" "$input" \
			| grep -q '^ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad'
		rm -f "$input"
	]])
	return true
end
