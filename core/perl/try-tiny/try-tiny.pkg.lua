local version = ZOI.VERSION or "0.32"
local sha512 = "18610525e1b754760f41a5d9a836a4e78c22ba1b008f7ac16b2796916ef688b03c7cc3002cfc61b274492455a906e75dbe0e2a06ead4e08b33e1c6a0a8569c4e"
-- CPAN releases are not signed. The hash was checked against the sha256
-- CPAN publishes for the release and Gentoo's Manifest.

metadata({
	name = "try-tiny",
	repo = "core/perl",
	version = version,
	revision = "1",
	description = "Minimal try/catch with proper preservation of $@",
	website = "https://metacpan.org/dist/Try-Tiny",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "ETHER",
		website = "https://metacpan.org/author/ETHER",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "perl", "library", "error-handling" },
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
			"https://cpan.metacpan.org/authors/id/E/ET/ETHER/Try-Tiny-$VER.tar.gz" \
			-o "Try-Tiny-$VER.tar.gz"
		echo "$SHA512  Try-Tiny-$VER.tar.gz" | sha512sum -c -
		tar -xf "Try-Tiny-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "Try-Tiny-$VER"
		PERL_MM_USE_DEFAULT=1 perl Makefile.PL INSTALLDIRS=vendor
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "Try-Tiny-$VER"
		make install DESTDIR="$ROOT"
		find "$ROOT" \( -name perllocal.pod -o -name .packlist \) -delete
	]],
		opts
	)
	zlicense("Try-Tiny-" .. version .. "/LICENCE")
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
