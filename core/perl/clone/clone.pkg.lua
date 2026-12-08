local version = ZOI.VERSION or "0.51"
local sha512 = "6d0366f2ec22074a84f9ee81d17156b0e5e9e17e23f9d6a47e1eaeb15e587ffc26053d69d6661979f51f9bf387ade4c38c2365c84d234cbf1af468d6bd94ccd2"
-- CPAN releases are not signed. The hash was checked against the sha256
-- CPAN publishes for the release.

metadata({
	name = "clone",
	repo = "core/perl",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Recursively copy Perl datatypes",
	website = "https://metacpan.org/dist/Clone",
	license = "Artistic-1.0-Perl OR GPL-1.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "ATOOMIC",
		website = "https://metacpan.org/author/ATOOMIC",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "perl", "library", "data-structures" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/perl",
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

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://cpan.metacpan.org/authors/id/A/AT/ATOOMIC/Clone-$VER.tar.gz" \
			-o "Clone-$VER.tar.gz"
		echo "$SHA512  Clone-$VER.tar.gz" | sha512sum -c -
		tar -xf "Clone-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "Clone-$VER"
		PERL_MM_USE_DEFAULT=1 perl Makefile.PL INSTALLDIRS=vendor
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "Clone-$VER"
		make install DESTDIR="$ROOT"
		find "$ROOT" \( -name perllocal.pod -o -name .packlist \) -delete
	]],
		opts
	)
	-- The distribution has no license file; this states its license.
	zlicense("Clone-" .. version .. "/README.md")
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
