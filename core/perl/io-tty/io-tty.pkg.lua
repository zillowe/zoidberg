local version = ZOI.VERSION or "1.31"
local perl = REQUIRE("perl")
local sh = REQUIRE("sh")
local sha512 =
	"be4d306aca7e5214bdef9ccfa3079d09142938d5b3804a246facfe0becbf4562d503dd1a56c914b2ac88a8f3134e2688e4d5d681e9644115dd5fd01c5bda84bc"
-- CPAN releases are not signed. The hash matches Alpine Linux's APKBUILD
-- (sha512); its sha256 is the one MetaCPAN publishes.

-- As Arch Linux builds it (Makefile.PL into the vendor directories), with
-- upstream's tests: IO::Tty and IO::Pty, pseudo-terminals for Perl
-- (IPC::Run drives programs through them).

metadata({
	name = "io-tty",
	repo = "core/perl",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Pseudo ttys and constants",
	website = "https://metacpan.org/dist/IO-Tty",
	license = "Artistic-1.0-Perl OR GPL-1.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Todd Rinaldo",
		website = "https://metacpan.org/author/TODDR",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "perl-IO-Tty", pacman = "perl-io-tty", apt = "libio-pty-perl" },
	},
	tags = { "perl", "library", "terminal", "pty" },
	sources = {
		{
			url = {
				"https://cpan.metacpan.org/authors/id/T/TO/TODDR/IO-Tty-" .. version .. ".tar.gz",
				"https://www.cpan.org/authors/id/T/TO/TODDR/IO-Tty-" .. version .. ".tar.gz",
			},
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/gzip",
					"zoi:@core/make",
					"zoi:@core/perl",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/perl",
		},
	},
})

local src = "IO-Tty-" .. version

function build()
	perl.build(src)
end

function package()
	perl.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests; then the staged modules load and a pseudo-terminal
	-- opens and its slave is a terminal.
	sh.run([[cd "$SRC" && make test]], { SRC = src })
	perl.test_load({ "IO::Tty", "IO::Pty" })
	sh.run([=[
		vendorlib="$(perl -MConfig -e 'print $Config{vendorlib}')"
		vendorarch="$(perl -MConfig -e 'print $Config{vendorarch}')"
		perl -I"$ROOT$vendorlib" -I"$ROOT$vendorarch" -MIO::Pty -e 'my $p = IO::Pty->new or exit 1; exit(-t $p->slave ? 0 : 1)'
	]=])
	return true
end
