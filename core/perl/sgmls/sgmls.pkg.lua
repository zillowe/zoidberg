local version = ZOI.VERSION or "1.1"
local sha512 = "0ca3f0f3265f20661ae88ad4764fbf82f226382f79f62c01653265cc7372524dfdf30ce5abffc0344624f5e6138e483952471f8c18d59794b40035af0b7526bc"
-- CPAN releases are not signed. The hash matches Gentoo's Manifest (MetaCPAN
-- no longer indexes this release).

metadata({
	name = "sgmls",
	repo = "core/perl",
	version = version,
	revision = "1",
	description = "A perl5 class library for parsing the output from James Clark's SGMLS and NSGMLS parsers",
	website = "https://metacpan.org/dist/SGMLSpm",
	license = "GPL-2.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "RAAB",
		website = "https://metacpan.org/author/RAAB",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "sgmlspl" },
		hints = { dnf = "perl-SGMLSpm", pacman = "perl-sgmls" },
	},
	tags = { "perl", "library", "sgml", "parser" },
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
			"https://cpan.metacpan.org/authors/id/R/RA/RAAB/SGMLSpm-$VER.tar.gz" \
			-o "SGMLSpm-$VER.tar.gz"
		echo "$SHA512  SGMLSpm-$VER.tar.gz" | sha512sum -c -
		tar -xf "SGMLSpm-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "SGMLSpm-$VER"
		PERL_MM_USE_DEFAULT=1 perl Makefile.PL INSTALLDIRS=vendor
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "SGMLSpm-$VER"
		make install DESTDIR="$ROOT"
		ln -s vendor_perl/sgmlspl.pl "$ROOT/usr/bin/sgmlspl"
		find "$ROOT" \( -name perllocal.pod -o -name .packlist \) -delete
	]],
		opts
	)
	zlicense("SGMLSpm-" .. version .. "/COPYING")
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
