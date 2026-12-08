local version = ZOI.VERSION or "1.303"
local sha512 = "48c2541d08976fba154816d4f803cc20d8d51f8a7e4084cd85e23f7559868611adcce133f7dd8728cb21bbec67c325a99e68e36149b4ae3bfae97a6e57f4b806"
-- CPAN releases are not signed. The hash was checked against the sha256
-- CPAN publishes for the release and Gentoo's Manifest.

metadata({
	name = "mime-base32",
	repo = "core/perl",
	version = version,
	revision = "1",
	description = "Base32 encoder and decoder",
	website = "https://metacpan.org/dist/MIME-Base32",
	license = "Artistic-1.0-Perl OR GPL-1.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "REHSACK",
		website = "https://metacpan.org/author/REHSACK",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "perl", "library", "encoding" },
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
			"https://cpan.metacpan.org/authors/id/R/RE/REHSACK/MIME-Base32-$VER.tar.gz" \
			-o "MIME-Base32-$VER.tar.gz"
		echo "$SHA512  MIME-Base32-$VER.tar.gz" | sha512sum -c -
		tar -xf "MIME-Base32-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "MIME-Base32-$VER"
		PERL_MM_USE_DEFAULT=1 perl Makefile.PL INSTALLDIRS=vendor
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "MIME-Base32-$VER"
		make install DESTDIR="$ROOT"
		find "$ROOT" \( -name perllocal.pod -o -name .packlist \) -delete
	]],
		opts
	)
	zlicense("MIME-Base32-" .. version .. "/LICENSE")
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
