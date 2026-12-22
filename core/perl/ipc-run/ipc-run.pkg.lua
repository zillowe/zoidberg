local version = ZOI.VERSION or "20260402.0"
local perl = REQUIRE("perl")
local sh = REQUIRE("sh")
local sha512 =
	"0954ac1c6fc8cc51647e01518d7bc87d4060de352b86d915a63036494088bb5558775d79e2093dd2809c2e8b43a74d5e253c88b4d1ae9820766abcf74ad17d55"
-- CPAN releases are not signed. The hash matches Alpine Linux's APKBUILD
-- (sha512); its sha256 is the one MetaCPAN publishes.

-- As Arch Linux builds it (Makefile.PL into the vendor directories, with
-- IO::Pty), with upstream's tests: IPC::Run runs and pipes subprocesses
-- (PostgreSQL's TAP tests use it).

metadata({
	name = "ipc-run",
	repo = "core/perl",
	version = version,
	revision = "1",
	description = "System() and background procs w/ piping, redirs, ptys",
	website = "https://metacpan.org/dist/IPC-Run",
	license = "Artistic-1.0-Perl OR GPL-1.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Barrie Slaymaker and Todd Rinaldo",
		website = "https://metacpan.org/dist/IPC-Run",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "perl-IPC-Run", pacman = "perl-ipc-run", apt = "libipc-run-perl" },
	},
	tags = { "perl", "library", "process" },
	sources = {
		{
			url = {
				"https://cpan.metacpan.org/authors/id/T/TO/TODDR/IPC-Run-" .. version .. ".tar.gz",
				"https://www.cpan.org/authors/id/T/TO/TODDR/IPC-Run-" .. version .. ".tar.gz",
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
			"zoi:@core/perl",
			"zoi:@core/perl/io-tty",
		},
	},
})

local src = "IPC-Run-" .. version

function build()
	perl.build(src)
end

function package()
	perl.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests; then the staged modules load and a pipe through tr
	-- round-trips.
	sh.run([[cd "$SRC" && make test]], { SRC = src })
	perl.test_load({ "IPC::Run" })
	sh.run([=[
		vendorlib="$(perl -MConfig -e 'print $Config{vendorlib}')"
		vendorarch="$(perl -MConfig -e 'print $Config{vendorarch}')"
		perl -I"$ROOT$vendorlib" -I"$ROOT$vendorarch" -MIPC::Run=run -e 'my $out; run([qw(tr a-z A-Z)], \"abc", \$out) or exit 1; exit($out eq "ABC" ? 0 : 1)'
	]=])
	return true
end
