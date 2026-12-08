local version = ZOI.VERSION or "1.201"
local sha512 = "b22b55f4e45748da0e8aca556dc2155ef2dbcfe42ac5cbe4aa59e4cc13c95a141e6324a9ab0acd7fbc3d97e761e0778176df0f7e726af837a7b7d075106ad8d0"
-- CPAN releases are not signed. The tarball's sha256 matches Arch Linux's
-- sha256sums for it.

metadata({
	name = "algorithm-diff",
	repo = "core/perl",
	version = version,
	revision = "1",
	description = "Perl/CPAN Algorithm::Diff module - compute intelligent differences between two files or lists",
	website = "https://metacpan.org/release/Algorithm-Diff",
	license = "Artistic-1.0-Perl OR GPL-1.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Ned Konz and Tye McQueen",
		website = "https://metacpan.org/release/Algorithm-Diff",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "perl", "library", "diff" },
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
		CPAN_PATH = "R/RJ/RJBS",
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
		fetch "Algorithm-Diff-$VER.tar.gz"
		echo "$SHA512  Algorithm-Diff-$VER.tar.gz" | sha512sum -c -
		tar -xf "Algorithm-Diff-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "Algorithm-Diff-$VER"
		perl Makefile.PL INSTALLDIRS=vendor
		make
	]],
		opts
	)
end

function package()
	-- As Arch Linux: the module and its documentation, not the example
	-- scripts in bin/.
	cmd(
		[[
		cd "Algorithm-Diff-$VER"
		make DESTDIR="$ROOT" pure_install doc_install
		# Build-host bookkeeping files that must not be shipped
		find "$ROOT" \( -name perllocal.pod -o -name .packlist \) -delete
		find "$ROOT" -depth -type d -empty -delete
	]],
		opts
	)
	-- Upstream ships no license file; the module's POD only says "under the
	-- same terms as Perl". LICENSE.Perl is the standard Perl 5 terms text
	-- (as in @core/perl/mailtools) with the module's copyright line.
	zlicense("${pkgluadir}/files/LICENSE.Perl", "LICENSE")
	zdoc("Algorithm-Diff-" .. version .. "/README")
end

function test()
	cmd([[perl -I"$ROOT/usr/share/perl5/vendor_perl" -MAlgorithm::Diff -e 1]], opts)
	return true
end
