local version = ZOI.VERSION or "6.24"
local sha512 = "db34ff12b5782c213c35e500f8b6de1f11887b514fdb43e3a2ab6eeeb04917a66171a41ea548d04a4d62a2963eb09e5ec98a9ce614d94f7ae67674f0aeae8afd"
-- CPAN releases are not signed. The hash was checked against the sha256
-- CPAN publishes for the release and Gentoo's Manifest.

metadata({
	name = "net-http",
	repo = "core/perl",
	version = version,
	revision = "1",
	description = "Low-level HTTP connection (client)",
	website = "https://metacpan.org/dist/Net-HTTP",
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
			"https://cpan.metacpan.org/authors/id/O/OA/OALDERS/Net-HTTP-$VER.tar.gz" \
			-o "Net-HTTP-$VER.tar.gz"
		echo "$SHA512  Net-HTTP-$VER.tar.gz" | sha512sum -c -
		tar -xf "Net-HTTP-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "Net-HTTP-$VER"
		PERL_MM_USE_DEFAULT=1 perl Makefile.PL INSTALLDIRS=vendor
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "Net-HTTP-$VER"
		make install DESTDIR="$ROOT"
		find "$ROOT" \( -name perllocal.pod -o -name .packlist \) -delete
	]],
		opts
	)
	zlicense("Net-HTTP-" .. version .. "/LICENSE")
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
