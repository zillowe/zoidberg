local version = ZOI.VERSION or "2024080801"
local sha512 = "dc1b9cc23e5e1ea8fc26e892098a3fe8fe9d25736cce5728364192eb26c8aba2a445c563037e037315d638b48e272e909654b9e27196a0d880e4ce6573937a56"
-- CPAN releases are not signed. The tarball's sha256 matches Arch Linux's
-- sha256sums for it.

metadata({
	name = "regexp-common",
	repo = "core/perl",
	version = version,
	revision = "1",
	description = "Perl/CPAN Regexp::Common module - provide commonly requested regular expressions",
	website = "https://metacpan.org/release/Regexp-Common",
	license = "Artistic-1.0-Perl OR Artistic-2.0 OR BSD-3-Clause OR MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Damian Conway and Abigail",
		website = "https://metacpan.org/release/Regexp-Common",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "perl", "library", "regex" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/make",
					"zoi:@core/perl",
					"zoi:@core/tar",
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
local opts = {
	check = true,
	env = {
		VER = version,
		SHA512 = sha512,
		CPAN_PATH = "A/AB/ABIGAIL",
		PERL_MM_USE_DEFAULT = "1",
		PERL_AUTOINSTALL = "--skipdeps",
	},
}

function prepare()
	cmd(
		[[
		fetch() {
			for base in \
				"https://cpan.metacpan.org/authors/id/$CPAN_PATH" \
				"https://www.cpan.org/authors/id/$CPAN_PATH"; do
				curl -sSfL --retry 3 --retry-all-errors "$base/$1" -o "$1" && return 0
			done
			return 1
		}
		fetch "Regexp-Common-$VER.tar.gz"
		echo "$SHA512  Regexp-Common-$VER.tar.gz" | sha512sum -c -
		tar -xf "Regexp-Common-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "Regexp-Common-$VER"
		perl Makefile.PL INSTALLDIRS=vendor
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "Regexp-Common-$VER"
		make DESTDIR="$ROOT" install
		# Build-host bookkeeping files that must not be shipped
		find "$ROOT" \( -name perllocal.pod -o -name .packlist \) -delete
		find "$ROOT" -depth -type d -empty -delete
	]],
		opts
	)
	-- Offered under any of four licenses; COPYRIGHT says so and the others
	-- are their texts.
	local src = "Regexp-Common-" .. version
	zlicense(src .. "/COPYRIGHT")
	zlicense(src .. "/COPYRIGHT.AL")
	zlicense(src .. "/COPYRIGHT.AL2")
	zlicense(src .. "/COPYRIGHT.BSD")
	zlicense(src .. "/COPYRIGHT.MIT")
	zdoc(src .. "/README")
end

function test()
	cmd([[perl -I"$ROOT/usr/share/perl5/vendor_perl" -MRegexp::Common -e 1]], opts)
	return true
end
