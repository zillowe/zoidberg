local version = ZOI.VERSION or "1.46"
local perl = REQUIRE("perl")
local sh = REQUIRE("sh")
local sha512 =
	"8ff4e2484840298bdd4c618163a19cb216b3a036d982927669aca8dea3d0cb091b04f4f0fe21a9ec43df65f92e2a975721990f7424db2972127d891d67309398"
-- CPAN releases are not signed. The hash matches Alpine Linux's
-- APKBUILD and Arch Linux's PKGBUILD (sha512).

-- As Arch Linux builds it (Makefile.PL into the vendor directories), with
-- upstream's tests. syslinux's md5pass uses it.

metadata({
	name = "crypt-passwdmd5",
	repo = "core/perl",
	version = version,
	revision = "1",
	description = "Provide interoperable MD5-based crypt() functions",
	website = "https://metacpan.org/dist/Crypt-PasswdMD5",
	license = "Artistic-1.0-Perl OR GPL-1.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Ron Savage, Luis E. Muñoz and Poul-Henning Kamp",
		website = "https://metacpan.org/author/RSAVAGE",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "perl-Crypt-PasswdMD5", pacman = "perl-crypt-passwdmd5", apt = "libcrypt-passwdmd5-perl" },
	},
	tags = { "perl", "library", "crypto", "password" },
	sources = {
		{
			url = {
				"https://cpan.metacpan.org/authors/id/R/RS/RSAVAGE/Crypt-PasswdMD5-" .. version .. ".tgz",
				"https://www.cpan.org/authors/id/R/RS/RSAVAGE/Crypt-PasswdMD5-" .. version .. ".tgz",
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
			"zoi:@core/perl/crypt-urandom",
		},
	},
	-- What the package imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@core/perl/crypt-urandom",
		},
	},
})

local src = "Crypt-PasswdMD5-" .. version

function build()
	perl.build(src)
end

function package()
	perl.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests; then the staged module makes the
	-- known MD5-crypt hash of "password" with the salt "saltsalt".
	sh.run([[cd "$SRC" && make test]], { SRC = src })
	perl.test_load({ "Crypt::PasswdMD5" })
	sh.run([[
		vendorlib="$(perl -MConfig -e 'print $Config{vendorlib}')"
		perl -I"$ROOT$vendorlib" -MCrypt::PasswdMD5=unix_md5_crypt -e 'exit(unix_md5_crypt("password", "saltsalt") eq q{$1$saltsalt$qjXMvbEw8oaL.CzflDtaK/} ? 0 : 1)'
	]])
	return true
end
