local version = ZOI.VERSION or "2.13"
local perl = REQUIRE("perl")
local sh = REQUIRE("sh")
local sha512 =
	"44d0c57ecc7d2126a0387552e76c9204e45fba174af6ff7abc1c9ae00d549eb7370ee20948caf12fafefedec0098b8231249d14b109c53470ee1d5bf3de3305d"
-- CPAN releases are not signed. The hash matches Alpine Linux's
-- APKBUILD (sha512) and Arch Linux's sha256sums.

-- As Arch Linux builds it (Makefile.PL into the vendor directories), with
-- upstream's tests. Alpine Linux's patch for a crash on a wrong object
-- type is not carried (Arch builds the release as is).

metadata({
	name = "digest-sha1",
	repo = "core/perl",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Perl interface to the SHA-1 algorithm",
	website = "https://metacpan.org/dist/Digest-SHA1",
	license = "Artistic-1.0-Perl OR GPL-1.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Gisle Aas",
		website = "https://metacpan.org/author/GAAS",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "perl-Digest-SHA1", pacman = "perl-digest-sha1", apt = "libdigest-sha1-perl" },
	},
	tags = { "perl", "library", "hash", "crypto" },
	sources = {
		{
			url = {
				"https://cpan.metacpan.org/authors/id/G/GA/GAAS/Digest-SHA1-" .. version .. ".tar.gz",
				"https://www.cpan.org/authors/id/G/GA/GAAS/Digest-SHA1-" .. version .. ".tar.gz",
			},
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
					"zoi:@core/perl",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/perl",
			"zoi:@core/glibc",
		},
	},
})

local src = "Digest-SHA1-" .. version

function build()
	perl.build(src)
end

function package()
	perl.install(src)
	-- The distribution has no license file; its README states the license.
	zlicense(src .. "/README")
end

function test()
	-- Upstream's tests; then the staged module hashes FIPS 180-1's first
	-- test vector.
	sh.run([[cd "$SRC" && make test]], { SRC = src })
	perl.test_load({ "Digest::SHA1" })
	sh.run([[
		vendorlib="$(perl -MConfig -e 'print $Config{vendorlib}')"
		vendorarch="$(perl -MConfig -e 'print $Config{vendorarch}')"
		perl -I"$ROOT$vendorlib" -I"$ROOT$vendorarch" -MDigest::SHA1=sha1_hex -e 'exit(sha1_hex("abc") eq "a9993e364706816aba3e25717850c26c9cd0d89d" ? 0 : 1)'
	]])
	return true
end
