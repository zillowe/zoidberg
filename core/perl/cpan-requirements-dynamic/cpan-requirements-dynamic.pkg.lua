local version = ZOI.VERSION or "0.003"
local sha512 = "b0e92d2ba8bec9b280e143a7323e27e910477b5a4e003f93a55cff07aaa5feb4d4f49c9c720b1ff22fe97e594cb2c86d24d14750109977dbbc12d1672634dcfb"
-- CPAN releases are not signed. The hash was checked against the sha256
-- CPAN publishes for the release.

metadata({
	name = "cpan-requirements-dynamic",
	repo = "core/perl",
	version = version,
	revision = "1",
	description = "Dynamic prerequisites in meta files",
	website = "https://metacpan.org/dist/CPAN-Requirements-Dynamic",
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
	tags = { "perl", "library", "cpan", "build-tool" },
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
			"https://cpan.metacpan.org/authors/id/L/LE/LEONT/CPAN-Requirements-Dynamic-$VER.tar.gz" \
			-o "CPAN-Requirements-Dynamic-$VER.tar.gz"
		echo "$SHA512  CPAN-Requirements-Dynamic-$VER.tar.gz" | sha512sum -c -
		tar -xf "CPAN-Requirements-Dynamic-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "CPAN-Requirements-Dynamic-$VER"
		PERL_MM_USE_DEFAULT=1 perl Makefile.PL INSTALLDIRS=vendor
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "CPAN-Requirements-Dynamic-$VER"
		make install DESTDIR="$ROOT"
		find "$ROOT" \( -name perllocal.pod -o -name .packlist \) -delete
	]],
		opts
	)
	zlicense("CPAN-Requirements-Dynamic-" .. version .. "/LICENSE")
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
