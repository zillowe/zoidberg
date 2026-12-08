local version = ZOI.VERSION or "0.015"
local sha512 = "becfa766c0ba61d2e04e20a808f5de3ae9cd7747d347ce9b8b9851214f93d71e8fc411e4a4fe7c43d7ba6bb734b0d239eced50870c359c14aed58b96c1253ed3"
-- CPAN releases are not signed. The hash was checked against the sha256
-- CPAN publishes for the release and Gentoo's Manifest.

metadata({
	name = "extutils-installpaths",
	repo = "core/perl",
	version = version,
	revision = "1",
	description = "Build.PL install path logic made easy",
	website = "https://metacpan.org/dist/ExtUtils-InstallPaths",
	license = "Artistic-1.0-Perl OR GPL-1.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "LEONT",
		website = "https://metacpan.org/author/LEONT",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "perl", "library", "build-tool" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/make",
					"zoi:@core/perl",
					"zoi:@core/perl/extutils-config",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/perl",
			"zoi:@core/perl/extutils-config",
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
			"https://cpan.metacpan.org/authors/id/L/LE/LEONT/ExtUtils-InstallPaths-$VER.tar.gz" \
			-o "ExtUtils-InstallPaths-$VER.tar.gz"
		echo "$SHA512  ExtUtils-InstallPaths-$VER.tar.gz" | sha512sum -c -
		tar -xf "ExtUtils-InstallPaths-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "ExtUtils-InstallPaths-$VER"
		PERL_MM_USE_DEFAULT=1 perl Makefile.PL INSTALLDIRS=vendor
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "ExtUtils-InstallPaths-$VER"
		make install DESTDIR="$ROOT"
		find "$ROOT" \( -name perllocal.pod -o -name .packlist \) -delete
	]],
		opts
	)
	zlicense("ExtUtils-InstallPaths-" .. version .. "/LICENSE")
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
