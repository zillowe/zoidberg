local version = ZOI.VERSION or "6.03"
local sha512 = "240cb65e90295722ad386f24543d13899350f988fe814c0f8d1afba628beed4d24a8e6b47c9c7a09249827aaf40b820d87d3cc769e414de26afe9ea030a4e9ae"
-- CPAN releases are not signed. The hash was checked against the sha256
-- CPAN publishes for the release.

metadata({
	name = "www-robotrules",
	repo = "core/perl",
	version = version,
	revision = "1",
	description = "Database of robots.txt-derived permissions",
	website = "https://metacpan.org/dist/WWW-RobotRules",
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
	tags = { "perl", "library", "http" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/make",
					"zoi:@core/perl",
					"zoi:@core/perl/uri",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/perl",
			"zoi:@core/perl/uri",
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
			"https://cpan.metacpan.org/authors/id/O/OA/OALDERS/WWW-RobotRules-$VER.tar.gz" \
			-o "WWW-RobotRules-$VER.tar.gz"
		echo "$SHA512  WWW-RobotRules-$VER.tar.gz" | sha512sum -c -
		tar -xf "WWW-RobotRules-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "WWW-RobotRules-$VER"
		PERL_MM_USE_DEFAULT=1 perl Makefile.PL INSTALLDIRS=vendor
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "WWW-RobotRules-$VER"
		make install DESTDIR="$ROOT"
		find "$ROOT" \( -name perllocal.pod -o -name .packlist \) -delete
	]],
		opts
	)
	zlicense("WWW-RobotRules-" .. version .. "/LICENSE")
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
