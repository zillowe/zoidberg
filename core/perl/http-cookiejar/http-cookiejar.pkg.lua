local version = ZOI.VERSION or "0.014"
local sha512 = "98e6834574e28d8e278ba6f23817d7a4b0a072fea144f97db78e20881f622c01ddf4edff1dc5563c0fc46b22ba94fd9acfd18c9c81118c8c18c7d810f7534467"
-- CPAN releases are not signed. The hash was checked against the sha256
-- CPAN publishes for the release and Gentoo's Manifest.

metadata({
	name = "http-cookiejar",
	repo = "core/perl",
	version = version,
	revision = "1",
	description = "A minimalist HTTP user agent cookie jar",
	website = "https://metacpan.org/dist/HTTP-CookieJar",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "DAGOLDEN",
		website = "https://metacpan.org/author/DAGOLDEN",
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
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/perl",
			"zoi:@core/perl/http-date",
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
			"https://cpan.metacpan.org/authors/id/D/DA/DAGOLDEN/HTTP-CookieJar-$VER.tar.gz" \
			-o "HTTP-CookieJar-$VER.tar.gz"
		echo "$SHA512  HTTP-CookieJar-$VER.tar.gz" | sha512sum -c -
		tar -xf "HTTP-CookieJar-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "HTTP-CookieJar-$VER"
		PERL_MM_USE_DEFAULT=1 perl Makefile.PL INSTALLDIRS=vendor
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "HTTP-CookieJar-$VER"
		make install DESTDIR="$ROOT"
		find "$ROOT" \( -name perllocal.pod -o -name .packlist \) -delete
	]],
		opts
	)
	zlicense("HTTP-CookieJar-" .. version .. "/LICENSE")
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
