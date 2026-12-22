local version = ZOI.VERSION or "4.0.13"
local sh = REQUIRE("sh")
-- OpenPrinting's release tarball, pinned by Fedora's sources file for its
-- foomatic package (sha512). OpenPrinting publishes no signature; Arch
-- Linux builds the 4.0 branch's last commit (2020-01-31, the 4.0.13 code)
-- from git.
local sha512 =
	"da6a0dd9c0d7935d59a4bdd5454c1b7dcb81508f17a98ebfb9fd50fb6b5ed593f4b226715030f22c082c5328c7f7e99d775eeadcb444db5c8ad1441a11a179bf"

-- Foomatic's database engine: it generates PPD files from
-- @main/foomatic-db's XML (foomatic-ppdfile, also CUPS's "foomatic"
-- driver), configures print queues and sends jobs (foomatic-configure,
-- foomatic-printjob), with its Perl modules (Foomatic::*). HPLIP's
-- hp-setup uses it to look up hpijs PPDs. Built as Arch Linux builds it
-- (Perl modules in the vendor directory, programs in /usr/bin, CUPS as the
-- default spooler), with foomatic-rip from @main/cups-filters. Upstream
-- has no test suite: test() generates a PPD from the database.
-- Differences from Arch Linux: none of Arch's dependencies on Perl's
-- XML::LibXML, Clone and DBI, which the 4.0 code does not use (Fedora's
-- package does not have them either); a2ps, which configure only records
-- as a text filter path, is not packaged.

metadata({
	name = "foomatic-db-engine",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Foomatic's engine: generates PPD files from Foomatic's database",
	website = "https://openprinting.github.io/projects/02-foomatic/",
	git = "https://github.com/OpenPrinting/foomatic-db-engine",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "OpenPrinting",
		website = "https://openprinting.github.io/",
	},
	bins = {
		"foomatic-combo-xml",
		"foomatic-compiledb",
		"foomatic-configure",
		"foomatic-perl-data",
		"foomatic-ppd-options",
		"foomatic-ppd-to-xml",
		"foomatic-ppdfile",
		"foomatic-printjob",
		"foomatic-searchprinter",
	},
	backup = { "etc/foomatic/defaultspooler" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "foomatic-ppdfile" },
		hints = { dnf = "foomatic", pacman = "foomatic-db-engine", apt = "foomatic-db-engine" },
	},
	tags = { "c", "perl", "printing", "cups", "ppd" },
	sources = {
		{
			url = "https://www.openprinting.org/download/foomatic/foomatic-db-engine-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/gcc",
					"zoi:@core/libxml2",
					"zoi:@core/make",
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
					"zoi:@core/wget",
					"zoi:@main/cups",
					"zoi:@main/cups:dev",
					"zoi:@main/foomatic-db",
					"zoi:@main/ghostscript",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/glibc",
			"zoi:@core/libxml2",
			"zoi:@core/perl",
			-- foomatic-rip
			"zoi:@main/cups-filters",
		},
		optional = {
			"zoi:@main/foomatic-db:the printer, driver and option database to generate PPD files from",
		},
	},
	test = {
		required = {
			"zoi:@main/foomatic-db",
		},
	},
})

local src = "foomatic-db-engine-" .. version

function build()
	sh.run(
		[[
		export LIB_CUPS=/usr/lib/cups
		cd "$SRC"
		aclocal
		autoconf
		PERL_INSTALLDIRS=vendor ./configure --prefix=/usr --sbindir=/usr/bin --sysconfdir=/etc
		make
	]],
		{ SRC = src }
	)
end

function package()
	sh.run(
		[[
		make -C "$SRC" DESTDIR="$ROOT" install
		# As Arch Linux: CUPS is the default spooler.
		echo cups > "$ROOT/etc/foomatic/defaultspooler"
		install -Dm644 "$SRC/USAGE" "$SRC/README" -t "$ROOT/usr/share/doc/foomatic-db-engine/"
		# As Arch Linux: no perllocal.pod or .packlist.
		rm -rf "$ROOT/usr/lib/perl5"
		find "$ROOT" -name .packlist -delete
	]],
		{ SRC = src }
	)
	zlicense(src .. "/COPYING")
end

function test()
	-- With the staged engine and @main/foomatic-db: the combo compiler
	-- reads the database and foomatic-ppdfile writes a PPD for a printer
	-- and driver of it (HP LaserJet 4, ljet4).
	sh.run([[
		lib="$(find "$ROOT/usr" -type d -path '*/Foomatic' -printf '%h\n' | head -n1)"
		test -f "$lib/Foomatic/DB.pm"
		# The modules name the installed helpers by absolute path: a copy
		# of Foomatic::Defaults points them at the staged ones.
		w="$(mktemp -d "$PWD/foomatic-test.XXXXXX")"
		mkdir -p "$w/Foomatic"
		sed "s|'/usr/bin|'$ROOT/usr/bin|g; s|\"/usr/bin|\"$ROOT/usr/bin|g" \
			"$lib/Foomatic/Defaults.pm" > "$w/Foomatic/Defaults.pm"
		export PERL5LIB="$w:$lib"
		export PATH="$ROOT/usr/bin:$PATH"
		test "$(cat "$ROOT/etc/foomatic/defaultspooler")" = cups
		foomatic-ppdfile -p HP-LaserJet_4 -d ljet4 > ljet4.ppd
		head -n1 ljet4.ppd | grep -q '^\*PPD-Adobe'
		grep -q 'foomatic-rip' ljet4.ppd
		rm -rf ljet4.ppd "$w"
	]])
	return true
end
