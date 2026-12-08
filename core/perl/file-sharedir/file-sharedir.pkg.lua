local version = ZOI.VERSION or "1.118"
local sha512 = "890f33e96333f7b07707d722e59e7da9a287112062814ef294594ac67f2f7349f905c009e6cd70d3af3a4de85335b074ec5a61194f9b0495f3e793d6ca635853"
-- CPAN releases are not signed. The hash was checked against the sha256
-- CPAN publishes for the release and Gentoo's Manifest.

metadata({
	name = "file-sharedir",
	repo = "core/perl",
	version = version,
	revision = "1",
	description = "Locate per-dist and per-module shared files",
	website = "https://metacpan.org/dist/File-ShareDir",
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
	tags = { "perl", "library", "filesystem" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/make",
					"zoi:@core/perl",
					"zoi:@core/perl/class-inspector",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/perl",
			"zoi:@core/perl/class-inspector",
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
			"https://cpan.metacpan.org/authors/id/R/RE/REHSACK/File-ShareDir-$VER.tar.gz" \
			-o "File-ShareDir-$VER.tar.gz"
		echo "$SHA512  File-ShareDir-$VER.tar.gz" | sha512sum -c -
		tar -xf "File-ShareDir-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "File-ShareDir-$VER"
		PERL_MM_USE_DEFAULT=1 perl Makefile.PL INSTALLDIRS=vendor
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "File-ShareDir-$VER"
		make install DESTDIR="$ROOT"
		find "$ROOT" \( -name perllocal.pod -o -name .packlist \) -delete
	]],
		opts
	)
	zlicense("File-ShareDir-" .. version .. "/LICENSE")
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
