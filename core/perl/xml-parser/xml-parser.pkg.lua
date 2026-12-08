local version = ZOI.VERSION or "2.61"
local sha512 = "22c707f87b947f71cc2267e1c08e2464d75a9f11d4f869402add24178f4c8eed738aa4dc06745a957bf894e93215ce9afbba9477cd247daca9bb48c5266b5200"
-- CPAN releases are not signed. The hash was checked against the sha256
-- CPAN publishes for the release.

metadata({
	name = "xml-parser",
	repo = "core/perl",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A perl module for parsing XML documents",
	website = "https://metacpan.org/dist/XML-Parser",
	license = "Artistic-1.0-Perl OR GPL-1.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "TODDR",
		website = "https://metacpan.org/author/TODDR",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "perl", "library", "xml", "parser" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/expat",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/perl",
					"zoi:@core/perl/devel-checklib",
					"zoi:@core/perl/file-sharedir",
					"zoi:@core/perl/file-sharedir-install",
					"zoi:@core/perl/libwww",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/perl",
			"zoi:@core/perl/file-sharedir",
			"zoi:@core/perl/libwww",
			"zoi:@core/expat",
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
			"https://cpan.metacpan.org/authors/id/T/TO/TODDR/XML-Parser-$VER.tar.gz" \
			-o "XML-Parser-$VER.tar.gz"
		echo "$SHA512  XML-Parser-$VER.tar.gz" | sha512sum -c -
		tar -xf "XML-Parser-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "XML-Parser-$VER"
		PERL_MM_USE_DEFAULT=1 perl Makefile.PL INSTALLDIRS=vendor
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "XML-Parser-$VER"
		make install DESTDIR="$ROOT"
		find "$ROOT" \( -name perllocal.pod -o -name .packlist \) -delete
	]],
		opts
	)
	zlicense("XML-Parser-" .. version .. "/LICENSE")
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
