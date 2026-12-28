local version = ZOI.VERSION or "5.44.0"
local baseversion = string.match(version, "^(%d+%.%d+)") or version
-- Perl releases are not signed. This hash is taken from Gentoo's Manifest;
-- CPAN publishes a sha256 next to the tarball (perl-<version>.tar.xz.sha256.txt)
-- that can be used to cross-check it.
local sha512 = "734d00d00678add11544e8f483bf953e61ae391aa6a2bba61ec4e7727275e243cc411525d30e6a73f70ccc0603ebe85bc0c6dd69b0106a6162e21a4595d11075"

-- 93 packages depend on perl: the 46 modules nested under core/perl/, and
-- git, openssl (its build), autoconf, automake, texinfo, glibc, linux, rust
-- and others. The install paths below (core_perl, vendor_perl and
-- site_perl, the archlib with its version) and the threaded ABI are what
-- they were built against, and stay as they are.
--
-- Security: 5.44.0 has the fixes Rocky Linux 10 backports to 5.40
-- (CVE-2025-40909, CVE-2026-13221); the regex fixes below are Arch Linux's.
metadata({
	name = "perl",
	repo = "core",
	version = version,
	revision = "6",
	debug = { sub_package = true },
	description = "A highly capable, feature-rich programming language",
	website = "https://www.perl.org",
	license = "Artistic-1.0-Perl OR GPL-1.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Perl Foundation",
		website = "https://www.perl.org",
	},
	bins = { "perl" },
	-- In core_perl/CORE. Not as so:libperl.so: @core/postgresql, which has
	-- Perl as an optional dependency, would then require it.
	provides = { "libperl.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	quiet = { "build" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "perl" },
		hints = { dnf = "perl-interpreter", pacman = "perl" },
	},
	tags = { "c", "runtime", "interpreter", "perl" },
	sources = {
		{
			url = {
				"https://www.cpan.org/src/5.0/perl-" .. version .. ".tar.xz",
				"https://cpan.metacpan.org/src/5.0/perl-" .. version .. ".tar.xz",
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
					-- GDBM_File, NDBM_File and ODBM_File (libgdbm_compat)
					"zoi:@core/gdbm",
					"zoi:@core/libxcrypt",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/tar",
					"zoi:@core/xz",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gdbm",
			"zoi:@core/glibc",
			"zoi:@core/libxcrypt",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, BASEVER = baseversion } }

function prepare()
	cmd(
		[[
		cd "perl-$VER"

		# Fix regex super-linear cache countdown before the 64-bit cleanup:
		# https://github.com/Perl/perl5/commit/568e6fd238867bb9e99fa3f47cba3169009239e0
		patch -Np1 -i "$PKGLUADIR/patches/0001-regex-super-linear-cache-make-countdown-unsigned.patch"
		# Fix potential regex super-linear cache OOB access on very large matches:
		# https://github.com/Perl/perl5/commit/54cf3d44cbbedd17d774e9a37921963e8fd5d0cb
		patch -Np1 -i "$PKGLUADIR/patches/0002-regex-make-superlinear-cache-64-bit-clean.patch"

		# Reproducible patchlevel_date
		if [ -n "${SOURCE_DATE_EPOCH:-}" ]; then
			touch -h -d "@$SOURCE_DATE_EPOCH" patchlevel.h
		fi
	]],
		opts
	)
end

function build()
	-- As Arch Linux, GDBM_File, NDBM_File and ODBM_File are built with
	-- gdbm (and its ndbm/dbm compatibility library). DB_File is not: Arch
	-- builds it with db5.3, whose build needs autoconf, which needs perl.
	cmd(
		[[
		cd "perl-$VER"

		# Reproducible build overrides are only fully effective when loaded from file
		cp "$PKGLUADIR/files/config.over" .

		export TZ=UTC
		# The man directories are set explicitly: -des otherwise looks for one
		# on the build machine, and the minimal CI image has none, so every
		# man page was installed into / as <name>.0.
		./Configure -des -Dusethreads -Duseshrplib \
			-Doptimize="${CFLAGS:--O2 -pipe}" \
			-Dprefix=/usr -Dvendorprefix=/usr \
			-Dprivlib=/usr/share/perl5/core_perl \
			-Darchlib="/usr/lib/perl5/$BASEVER/core_perl" \
			-Dsitelib=/usr/share/perl5/site_perl \
			-Dsitearch="/usr/lib/perl5/$BASEVER/site_perl" \
			-Dvendorlib=/usr/share/perl5/vendor_perl \
			-Dvendorarch="/usr/lib/perl5/$BASEVER/vendor_perl" \
			-Dscriptdir=/usr/bin/core_perl \
			-Dsitescript=/usr/bin/site_perl \
			-Dvendorscript=/usr/bin/vendor_perl \
			-Dinc_version_list=none \
			-Dman1dir=/usr/share/man/man1 -Dman3dir=/usr/share/man/man3 \
			-Dsiteman1dir=/usr/share/man/man1 -Dsiteman3dir=/usr/share/man/man3 \
			-Dvendorman1dir=/usr/share/man/man1 -Dvendorman3dir=/usr/share/man/man3 \
			-Dman1ext=1perl -Dman3ext=3perl \
			-Dlddlflags="-shared ${LDFLAGS:-}" -Dldflags="${LDFLAGS:-}" \
			-Dnoextensions='DB_File'
		make -j"$(nproc)"
	]],
		opts
	)
end

function package()
	cmd(
		[[
		make -C "perl-$VER" DESTDIR="$ROOT" install

		# Change man page extensions for site and vendor module builds.
		# Set no mail address since bug reports should go to the bug tracker
		# and not someone's email.
		sed -e '/^man1ext=/ s/1perl/1p/' -e '/^man3ext=/ s/3perl/3pm/' \
			-e "/^cf_email=/ s/'.*'/''/" \
			-e "/^perladmin=/ s/'.*'/''/" \
			-i "$ROOT/usr/lib/perl5/$BASEVER/core_perl/Config_heavy.pl"

		# Set CPAN default config to use the site directories
		sed -e '/(makepl_arg =>/   s/""/"INSTALLDIRS=site"/' \
			-e '/(mbuildpl_arg =>/ s/""/"installdirs=site"/' \
			-i "$ROOT/usr/share/perl5/core_perl/CPAN/FirstTime.pm"

		# Profile scripts adding the perl script directories to PATH
		install -Dm644 "$PKGLUADIR/files/perlbin.sh" "$ROOT/etc/profile.d/perlbin.sh"
		install -Dm644 "$PKGLUADIR/files/perlbin.csh" "$ROOT/etc/profile.d/perlbin.csh"
		install -Dm755 "$PKGLUADIR/files/perlbin.fish" "$ROOT/usr/share/fish/vendor_conf.d/perlbin.fish"

		# Create the dirs so new installs already have them in PATH once
		# they install their first perl program
		install -dm755 "$ROOT/usr/bin/vendor_perl"
		install -dm755 "$ROOT/usr/bin/site_perl"

		rm -f "$ROOT/usr/bin/perl$VER"
	]],
		opts
	)

	-- Perl is dual-licensed: the Artistic License or the GPL (version 1 or later).
	zlicense("perl-" .. version .. "/Artistic")
	zlicense("perl-" .. version .. "/Copying")
end

function test()
	-- Upstream's test suite, as Arch Linux's check() runs it (with
	-- PERL_BUILD_PACKAGING, which skips the tests that only make sense in
	-- a perl source checkout), through the parallel harness so that it
	-- fits the CI job. Then the staged perl, with its own libperl and
	-- library directories first (not a build host's perl): its version and
	-- paths, and a script using core modules, XS ones included (threads,
	-- Digest::SHA, Storable, Encode, POSIX, GDBM_File).
	cmd(
		[[
		(
			cd "perl-$VER"
			TEST_JOBS="$(nproc)" PERL_BUILD_PACKAGING=1 make test_harness
		)
		arch="$ROOT/usr/lib/perl5/$BASEVER/core_perl"
		export LD_LIBRARY_PATH="$arch/CORE"
		export PERL5LIB="$ROOT/usr/share/perl5/core_perl:$arch"
		P="$ROOT/usr/bin/perl"
		"$P" -e 'exit($^V eq "v$ENV{VER}" ? 0 : 1)'
		test "$("$P" -MConfig -e 'print $Config{archlib}')" = "/usr/lib/perl5/$BASEVER/core_perl"
		test "$("$P" -MConfig -e 'print $Config{vendorlib}')" = /usr/share/perl5/vendor_perl
		test "$("$P" -MConfig -e 'print $Config{useithreads}')" = define
		test "$("$P" -MConfig -e 'print $Config{man3ext}')" = 3pm
		w="$(mktemp -d "$PWD/perl-test.XXXXXX")"
		cat > "$w/t.pl" <<'PERL'
use strict;
use warnings;
use threads;
use Digest::SHA qw(sha256_hex);
use Encode qw(encode decode);
use File::Temp qw(tempdir);
use GDBM_File;
use JSON::PP;
use List::Util qw(sum max);
use POSIX qw(floor);
use Storable qw(freeze thaw);

my @t = map { threads->create(sub { $_[0] * 2 }, $_) } 1 .. 4;
die "threads" unless sum(map { $_->join } @t) == 20;
die "sha" unless sha256_hex("abc") eq "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad";
die "encode" unless decode("UTF-8", encode("UTF-8", "\x{1F980}")) eq "\x{1F980}";
my $data = { name => "zoi", list => [ 1, 2, 3 ] };
die "storable" unless thaw(freeze($data))->{list}[2] == 3;
die "json" unless JSON::PP->new->canonical->encode($data) eq '{"list":[1,2,3],"name":"zoi"}';
die "posix" unless floor(-1.5) == -2 && max(3, 9, 4) == 9;
my $dir = tempdir(CLEANUP => 1);
tie my %db, 'GDBM_File', "$dir/db", &GDBM_WRCREAT, 0640 or die "gdbm: $!";
$db{zoi} = "berg";
untie %db;
tie %db, 'GDBM_File', "$dir/db", &GDBM_READER, 0640 or die "gdbm: $!";
die "gdbm value" unless $db{zoi} eq "berg";
print "ok\n";
PERL
		test "$("$P" "$w/t.pl")" = ok
		rm -rf "$w"
	]],
		opts
	)
	return true
end
