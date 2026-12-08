local version = ZOI.VERSION or "6.83"
local sha512 = "23d62d7319ae055f8bd3b103fd2b2d5f9a4d0f5d24e9a60448fba15f323d1b209c30ae2e276c7f5c295b41acee928af40316ae2c111a3f022aba7718e483ac62"
-- CPAN releases are not signed. The hash was checked against the sha256
-- CPAN publishes for the release.

metadata({
	name = "libwww",
	repo = "core/perl",
	version = version,
	revision = "1",
	description = "The World-Wide Web library for Perl",
	website = "https://metacpan.org/dist/libwww-perl",
	license = "Artistic-1.0-Perl OR GPL-1.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "OALDERS",
		website = "https://metacpan.org/author/OALDERS",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "perl", "library", "http", "networking" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/make",
					"zoi:@core/perl",
					"zoi:@core/perl/encode-locale",
					"zoi:@core/perl/file-listing",
					"zoi:@core/perl/html-parser",
					"zoi:@core/perl/http-cookiejar",
					"zoi:@core/perl/http-cookies",
					"zoi:@core/perl/http-daemon",
					"zoi:@core/perl/http-date",
					"zoi:@core/perl/http-negotiate",
					"zoi:@core/perl/lwp-mediatypes",
					"zoi:@core/perl/net-http",
					"zoi:@core/perl/try-tiny",
					"zoi:@core/perl/uri",
					"zoi:@core/perl/www-robotrules",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/perl",
			"zoi:@core/perl/encode-locale",
			"zoi:@core/perl/file-listing",
			"zoi:@core/perl/html-parser",
			"zoi:@core/perl/http-cookies",
			"zoi:@core/perl/http-daemon",
			"zoi:@core/perl/http-cookiejar",
			"zoi:@core/perl/http-date",
			"zoi:@core/perl/http-negotiate",
			"zoi:@core/perl/lwp-mediatypes",
			"zoi:@core/perl/net-http",
			"zoi:@core/perl/try-tiny",
			"zoi:@core/perl/uri",
			"zoi:@core/perl/www-robotrules",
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
			"https://cpan.metacpan.org/authors/id/O/OA/OALDERS/libwww-perl-$VER.tar.gz" \
			-o "libwww-perl-$VER.tar.gz"
		echo "$SHA512  libwww-perl-$VER.tar.gz" | sha512sum -c -
		tar -xf "libwww-perl-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "libwww-perl-$VER"
		PERL_MM_USE_DEFAULT=1 perl Makefile.PL INSTALLDIRS=vendor
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "libwww-perl-$VER"
		make install DESTDIR="$ROOT"
		find "$ROOT" \( -name perllocal.pod -o -name .packlist \) -delete
	]],
		opts
	)
	zlicense("libwww-perl-" .. version .. "/LICENSE")
end

function test()
	cmd(
		[[
		find "$ROOT/usr" -name "*.pm" | grep -q .
	]],
		opts
	)
	return true
end
