local version = ZOI.VERSION or "1.05"
local sha512 = "68ed5732fd3645eca2ea54080067677a48f90fc5a594a1b453a322f3127e67a984d539cb5fd41ac63a03b9dab693c070b65e3c70a2a677dc61b4634f3e212d06"
-- CPAN releases are not signed. The hash was checked against the sha256
-- CPAN publishes for the release and Gentoo's Manifest.

metadata({
	name = "encode-locale",
	repo = "core/perl",
	version = version,
	revision = "1",
	description = "Determine the locale encoding",
	website = "https://metacpan.org/dist/Encode-Locale",
	license = "Artistic-1.0-Perl OR GPL-1.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "GAAS",
		website = "https://metacpan.org/author/GAAS",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "perl", "library", "locale", "encoding" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/make",
					"zoi:@core/perl",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/perl",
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
			"https://cpan.metacpan.org/authors/id/G/GA/GAAS/Encode-Locale-$VER.tar.gz" \
			-o "Encode-Locale-$VER.tar.gz"
		echo "$SHA512  Encode-Locale-$VER.tar.gz" | sha512sum -c -
		tar -xf "Encode-Locale-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "Encode-Locale-$VER"
		PERL_MM_USE_DEFAULT=1 perl Makefile.PL INSTALLDIRS=vendor
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "Encode-Locale-$VER"
		make install DESTDIR="$ROOT"
		find "$ROOT" \( -name perllocal.pod -o -name .packlist \) -delete
	]],
		opts
	)
	-- The distribution has no license file; this states its license.
	zlicense("Encode-Locale-" .. version .. "/README")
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
