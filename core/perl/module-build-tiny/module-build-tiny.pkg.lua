local version = ZOI.VERSION or "0.053"
local sha512 = "93707530cfb010d27bc21177cebabb17e820158ef813853d8c664570de9b40c54bb86d9b03db0964245530e72661b3c527159d7c6f836c6468c4bde24f6f6719"
-- CPAN releases are not signed. The hash was checked against the sha256
-- CPAN publishes for the release.

metadata({
	name = "module-build-tiny",
	repo = "core/perl",
	version = version,
	revision = "1",
	description = "A tiny replacement for Module::Build",
	website = "https://metacpan.org/dist/Module-Build-Tiny",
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
					"zoi:@core/perl/cpan-requirements-dynamic",
					"zoi:@core/perl/extutils-config",
					"zoi:@core/perl/extutils-helpers",
					"zoi:@core/perl/extutils-installpaths",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/perl",
			"zoi:@core/perl/extutils-config",
			"zoi:@core/perl/extutils-helpers",
			"zoi:@core/perl/extutils-installpaths",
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
			"https://cpan.metacpan.org/authors/id/L/LE/LEONT/Module-Build-Tiny-$VER.tar.gz" \
			-o "Module-Build-Tiny-$VER.tar.gz"
		echo "$SHA512  Module-Build-Tiny-$VER.tar.gz" | sha512sum -c -
		tar -xf "Module-Build-Tiny-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "Module-Build-Tiny-$VER"
		perl Build.PL --installdirs=vendor
		./Build
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "Module-Build-Tiny-$VER"
		./Build install --destdir="$ROOT"
		find "$ROOT" \( -name perllocal.pod -o -name .packlist \) -delete
	]],
		opts
	)
	zlicense("Module-Build-Tiny-" .. version .. "/LICENSE")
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
