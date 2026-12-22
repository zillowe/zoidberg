local version = ZOI.VERSION or "9999.32"
local sha512 =
	"413337e0257e95e8e8d2aabf684bec81e746000a741809935b058490b8c42b494064f724e618b250330d8bb67a0a7a2a5adad17e3e6c96d4b193531a192a4d56"
-- CPAN releases are not signed. The hash matches Gentoo's Manifest
-- (dev-perl/File-Slurp); CPAN's CHECKSUMS and Arch Linux list its sha256.
local sha256 = "4c3c21992a9d42be3a79dd74a3c83d27d38057269d65509a2f555ea0fb2bc5b0"

metadata({
	name = "file-slurp",
	repo = "core/perl",
	version = version,
	revision = "1",
	description = "Perl/CPAN File::Slurp module - Simple and efficient reading/writing/modifying of complete files",
	website = "https://metacpan.org/release/File-Slurp",
	license = "Artistic-1.0-Perl OR GPL-1.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Uri Guttman",
		website = "https://metacpan.org/release/File-Slurp",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "perl", "library", "files" },
	sources = {
		{
			url = {
				"https://cpan.metacpan.org/authors/id/C/CA/CAPOEIRAB/File-Slurp-" .. version .. ".tar.gz",
				"https://www.cpan.org/authors/id/C/CA/CAPOEIRAB/File-Slurp-" .. version .. ".tar.gz",
			},
			sha512 = sha512,
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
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
		PERL_MM_USE_DEFAULT = "1",
		PERL_AUTOINSTALL = "--skipdeps",
	},
}

function build()
	-- As Arch Linux builds it.
	cmd(
		[[
		cd "File-Slurp-$VER"
		perl Makefile.PL INSTALLDIRS=vendor
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "File-Slurp-$VER"
		make DESTDIR="$ROOT" install
		# Build-host bookkeeping files that must not be shipped
		find "$ROOT" \( -name perllocal.pod -o -name .packlist \) -delete
		find "$ROOT" -depth -type d -empty -delete
	]],
		opts
	)
	-- No LICENSE file: the terms ("the same terms as Perl itself") are in
	-- README.md's COPYRIGHT & LICENSE section.
	zlicense("File-Slurp-" .. version .. "/README.md")
	zdoc("File-Slurp-" .. version .. "/Changes")
end

function test()
	-- Upstream's tests, then the staged module reads back what it wrote.
	cmd(
		[[
		make -C "File-Slurp-$VER" test
		perl -I"$ROOT/usr/share/perl5/vendor_perl" -MFile::Slurp -e '
			write_file("slurp.txt", "zoi\n");
			read_file("slurp.txt") eq "zoi\n" or die "read back failed\n";
			unlink "slurp.txt";
		'
	]],
		opts
	)
	return true
end
