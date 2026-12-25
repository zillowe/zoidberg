local version = ZOI.VERSION or "2.099"
local perl = REQUIRE("perl")
local sh = REQUIRE("sh")
local sha512 =
	"6e83451806ffdeb843099046ff13250fb1b66f5233f74d807b1a159f2387fab577928967f320d453507821a678bb8e87762f1cdb65aecba358ffa692d8993cfe"
-- CPAN releases are not signed. The hash matches Arch Linux's PKGBUILD
-- (sha512); its sha256 is the one MetaCPAN publishes.

-- As Arch Linux builds it (Makefile.PL into the vendor directories, its
-- prompt answered with the default), with upstream's tests (local servers
-- on the loopback interface): IO::Socket::SSL, TLS sockets for Perl on
-- Net::SSLeay (wget's test suite serves HTTPS with it). The CA store is the
-- system's (OpenSSL's default paths), as in Arch Linux; Mozilla::CA is not
-- needed.

metadata({
	name = "io-socket-ssl",
	repo = "core/perl",
	version = version,
	revision = "1",
	description = "SSL sockets with IO::Socket interface",
	website = "https://metacpan.org/dist/IO-Socket-SSL",
	license = "Artistic-1.0-Perl OR GPL-1.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Steffen Ullrich",
		website = "https://metacpan.org/author/SULLR",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "perl-IO-Socket-SSL", pacman = "perl-io-socket-ssl", apt = "libio-socket-ssl-perl" },
	},
	tags = { "perl", "library", "tls", "network" },
	sources = {
		{
			url = {
				"https://cpan.metacpan.org/authors/id/S/SU/SULLR/IO-Socket-SSL-" .. version .. ".tar.gz",
				"https://www.cpan.org/authors/id/S/SU/SULLR/IO-Socket-SSL-" .. version .. ".tar.gz",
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
			"zoi:@core/perl/net-ssleay",
			"zoi:@core/perl/uri",
		},
	},
	-- What the package imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@core/perl/net-ssleay",
			"zoi:@core/perl/uri",
		},
	},
})

local src = "IO-Socket-SSL-" .. version

function build()
	sh.run(
		[[
		cd "$SRC"
		yes '' | PERL_MM_USE_DEFAULT=1 perl Makefile.PL INSTALLDIRS=vendor
		make
	]],
		{ SRC = src }
	)
end

function package()
	perl.install(src)
	-- The distribution has no license file; its README states the license.
	zlicense(src .. "/README")
end

function test()
	-- Upstream's tests; then the staged modules load and it creates a
	-- self-signed certificate.
	sh.run([[cd "$SRC" && make test]], { SRC = src })
	perl.test_load({ "IO::Socket::SSL", "IO::Socket::SSL::Utils" })
	sh.run([=[
		vendorlib="$(perl -MConfig -e 'print $Config{vendorlib}')"
		vendorarch="$(perl -MConfig -e 'print $Config{vendorarch}')"
		perl -I"$ROOT$vendorlib" -I"$ROOT$vendorarch" -MIO::Socket::SSL::Utils -e 'my ($c, $k) = CERT_create(CA => 1, subject => { CN => "test" }); exit(PEM_cert2string($c) =~ /BEGIN CERTIFICATE/ ? 0 : 1)'
	]=])
	return true
end
