local version = ZOI.VERSION or "6.12"
local sha512 = "3ef2bef4bdd38a2785463ccdbec0f7c8a1fb95db286c3fd23499dfdccc572c0d396a1a6810cfb6a9f454a95d502d24d21c756653564f86c7c3aa3a2b2a5deb83"
-- CPAN releases are not signed. The hash was checked against the sha256
-- CPAN publishes for the release.

metadata({
	name = "http-cookies",
	repo = "core/perl",
	version = version,
	revision = "1",
	description = "HTTP cookie jars",
	website = "https://metacpan.org/dist/HTTP-Cookies",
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
	tags = { "perl", "library", "http", "cookies" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/make",
					"zoi:@core/perl",
					"zoi:@core/perl/http-date",
					"zoi:@core/perl/http-message",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/perl",
			"zoi:@core/perl/http-date",
			"zoi:@core/perl/http-message",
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
			"https://cpan.metacpan.org/authors/id/O/OA/OALDERS/HTTP-Cookies-$VER.tar.gz" \
			-o "HTTP-Cookies-$VER.tar.gz"
		echo "$SHA512  HTTP-Cookies-$VER.tar.gz" | sha512sum -c -
		tar -xf "HTTP-Cookies-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "HTTP-Cookies-$VER"
		PERL_MM_USE_DEFAULT=1 perl Makefile.PL INSTALLDIRS=vendor
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "HTTP-Cookies-$VER"
		make install DESTDIR="$ROOT"
		find "$ROOT" \( -name perllocal.pod -o -name .packlist \) -delete
	]],
		opts
	)
	zlicense("HTTP-Cookies-" .. version .. "/LICENSE")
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
