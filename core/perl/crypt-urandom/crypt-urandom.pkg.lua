local version = ZOI.VERSION or "0.55"
local perl = REQUIRE("perl")
local sh = REQUIRE("sh")
local sha512 =
	"84c050078668842eeb377181fdfa3c0170919e2c39b18c4d02bbd4ac638f3ff35f98981afe13d0b2a3cf6f844934a030b1da1121272bc8c15f9db8bd2450bdb7"
-- CPAN releases are not signed. The hash matches Alpine Linux's
-- APKBUILD (sha512); its sha256 is the one MetaCPAN publishes.

-- As Arch Linux builds it (Makefile.PL into the vendor directories), with
-- upstream's tests, the POD test (t/pod.t, with Test::Pod) among them.

metadata({
	name = "crypt-urandom",
	repo = "core/perl",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Provide non blocking randomness",
	website = "https://metacpan.org/dist/Crypt-URandom",
	license = "Artistic-1.0-Perl OR GPL-1.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "David Dick",
		website = "https://metacpan.org/author/DDICK",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "perl-Crypt-URandom", pacman = "perl-crypt-urandom", apt = "libcrypt-urandom-perl" },
	},
	tags = { "perl", "library", "random", "crypto" },
	sources = {
		{
			url = {
				"https://cpan.metacpan.org/authors/id/D/DD/DDICK/Crypt-URandom-" .. version .. ".tar.gz",
				"https://www.cpan.org/authors/id/D/DD/DDICK/Crypt-URandom-" .. version .. ".tar.gz",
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
	test = {
		required = {
			"zoi:@core/perl/test-pod",
		},
	},
})

local src = "Crypt-URandom-" .. version

function build()
	perl.build(src)
end

function package()
	perl.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests; then the staged module reads 32 random bytes.
	sh.run([[cd "$SRC" && make test]], { SRC = src })
	perl.test_load({ "Crypt::URandom" })
	sh.run([[
		vendorlib="$(perl -MConfig -e 'print $Config{vendorlib}')"
		vendorarch="$(perl -MConfig -e 'print $Config{vendorarch}')"
		perl -I"$ROOT$vendorlib" -I"$ROOT$vendorarch" -MCrypt::URandom=urandom -e 'exit(length(urandom(32)) == 32 ? 0 : 1)'
	]])
	return true
end
