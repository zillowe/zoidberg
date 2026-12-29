local version = ZOI.VERSION or "1.23.12"
local sh = REQUIRE("sh")
-- Debian's source tarball, which is upstream's release (dpkg is a native
-- Debian package). The sha256 in Debian's .dsc, signed by dpkg's maintainer
-- Guillem Jover (key 4F3E74F436050C10F5696574B972BF3EA4AE57A3, in Arch
-- Linux's validpgpkeys), was checked against this file.
local sha512 =
	"e38e4003b1d0cacacdd73d6d8f69e1c1a1b93697ef9bb39ea3e8b9ee37f310b797f369b4b0b75675bf344a886a19dcc0c0f79ab88dae7b15d34c54987b025c6a"

-- Only the tools that make and read Debian packages, for building .deb
-- files on systems that do not use them: dpkg-deb, dpkg-split, dpkg-dev's
-- programs (dpkg-shlibdeps, dpkg-architecture, dpkg-buildflags,
-- dpkg-source...) with their Perl modules, dpkg itself (which they ask for
-- the architecture and to compare versions) and dpkg-query (which
-- dpkg-shlibdeps runs). Zoi is the package manager, so there is no database
-- (/var/lib/dpkg), and patches/0001 keeps dpkg from creating one: it refuses
-- to install anything. Not installed either: dpkg's configuration, its database backup, the polkit
-- action, update-alternatives (Zoi has its own alternatives),
-- start-stop-daemon, dselect, and the tools that packages' scripts change
-- the database with.
--
-- Without a database dpkg-shlibdeps knows no packages: it takes a library's
-- dependency from debian/shlibs.local, or needs --ignore-missing-info; and
-- dpkg-buildpackage needs --admindir with a `status` file (an empty one with
-- -d).
--
-- Built as Arch Linux builds it otherwise, with translated manual pages
-- (po4a), as Debian's. libdpkg, a static library without a stable
-- interface that only package managers link, is not shipped.

metadata({
	name = "dpkg",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Tools that make and inspect Debian packages (.deb), not for installing them",
	website = "https://wiki.debian.org/Teams/Dpkg",
	git = "https://git.dpkg.org/git/dpkg/dpkg.git",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The dpkg developers",
		website = "https://wiki.debian.org/Teams/Dpkg",
	},
	bins = {
		"dpkg",
		"dpkg-architecture",
		"dpkg-buildapi",
		"dpkg-buildflags",
		"dpkg-buildpackage",
		"dpkg-buildtree",
		"dpkg-checkbuilddeps",
		"dpkg-deb",
		"dpkg-distaddfile",
		"dpkg-genbuildinfo",
		"dpkg-genchanges",
		"dpkg-gencontrol",
		"dpkg-gensymbols",
		"dpkg-mergechangelogs",
		"dpkg-name",
		"dpkg-parsechangelog",
		"dpkg-query",
		"dpkg-scanpackages",
		"dpkg-scansources",
		"dpkg-shlibdeps",
		"dpkg-source",
		"dpkg-split",
		"dpkg-vendor",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own packages stand in for this one.
	compat = {
		commands = { "dpkg-deb", "dpkg-shlibdeps" },
		hints = { dnf = "dpkg dpkg-dev", pacman = "dpkg", apt = "dpkg-dev" },
	},
	tags = { "debian", "deb", "packaging", "cli", "perl" },
	sources = {
		{
			url = {
				"https://deb.debian.org/debian/pool/main/d/dpkg/dpkg_" .. version .. ".tar.xz",
				"https://ftp.debian.org/debian/pool/main/d/dpkg/dpkg_" .. version .. ".tar.xz",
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
					"zoi:@core/bzip2",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/libmd",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
					"zoi:@core/po4a",
					"zoi:@core/tar",
					"zoi:@core/xz",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
				},
			},
		},
	},
	runtime = {
		required = {
			-- objdump, which dpkg-shlibdeps and dpkg-gensymbols read
			-- libraries with
			"zoi:@core/binutils",
			"zoi:@core/bzip2",
			"zoi:@core/glibc",
			"zoi:@core/gzip",
			"zoi:@core/libmd",
			"zoi:@core/patch",
			"zoi:@core/perl",
			"zoi:@core/tar",
			"zoi:@core/xz",
			"zoi:@core/zlib",
			"zoi:@core/zstd",
		},
		optional = {
			"zoi:@core/fakeroot: builds packages whose files belong to root",
			"zoi:@core/gcc: tells dpkg-architecture the system type to build for",
			"zoi:@core/gnupg: signs and verifies source packages",
			"zoi:@core/make: runs debian/rules",
			"zoi:@core/perl/locale-gettext: translated messages of the Perl programs",
		},
	},
	-- The staged programs run in test().
	test = {
		required = {
			"zoi:@core/binutils",
			"zoi:@core/gzip",
			"zoi:@core/patch",
			"zoi:@core/perl",
		},
	},
})

local src = "dpkg-" .. version

function prepare()
	sh.run([[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/0001-never-create-a-package-database.patch"]], { SRC = src })
end

function build()
	sh.run(
		[[
		cd "$SRC"
		./configure \
			--prefix=/usr \
			--sysconfdir=/etc \
			--localstatedir=/var \
			--sbindir=/usr/bin \
			--libexecdir=/usr/lib \
			--with-zshcompletionsdir=/usr/share/zsh/site-functions \
			--disable-dselect \
			--disable-start-stop-daemon \
			--disable-update-alternatives \
			--without-libselinux \
			--with-libmd \
			--with-libz \
			--with-libbz2 \
			--with-liblzma \
			--with-libzstd
		make -j"$(nproc)"
	]],
		{ SRC = src }
	)
end

function package()
	sh.run(
		[[
		make -C "$SRC" DESTDIR="$ROOT" install

		# No database, configuration, database backup or polkit action (see
		# the top).
		rm -rf "$ROOT/var" "$ROOT/etc" "$ROOT/usr/lib/dpkg" "$ROOT/usr/share/polkit-1"
		# The tools that change the database, with their manual pages in every
		# language.
		for tool in dpkg-divert dpkg-maintscript-helper dpkg-realpath dpkg-statoverride dpkg-trigger; do
			rm "$ROOT/usr/bin/$tool"
			find "$ROOT/usr/share/man" -name "$tool.1*" -delete
		done
		# The shell functions of those tools' scripts, and libdpkg.
		rm -rf "$ROOT/usr/share/dpkg/sh" "$ROOT/usr/include" "$ROOT/usr/lib/pkgconfig" "$ROOT/usr/share/aclocal"
		find "$ROOT/usr/lib" -name 'libdpkg.*' -delete
		find "$ROOT" -depth -type d -empty -delete
	]],
		{ SRC = src }
	)
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's test suite (the author's tests and those that need an
	-- installed dpkg skip themselves).
	sh.run([[make -C "$SRC" VERBOSE=1 check]], { SRC = src })

	-- The staged tools, with their own data and modules: a package is made,
	-- inspected and unpacked, dpkg-shlibdeps finds what the staged dpkg-deb
	-- links, and nothing of a package database is installed.
	sh.run(
		[=[
		export PATH="$ROOT/usr/bin:$PATH" DPKG_DATADIR="$ROOT/usr/share/dpkg"
		vendorlib="$(perl -MConfig -e 'print $Config{vendorlib}')"
		export PERL5LIB="$ROOT$vendorlib" LC_ALL=C
		perl -MDpkg -e 'exit($Dpkg::PROGVERSION eq $ENV{VER} ? 0 : 1)'
		arch="$(dpkg --print-architecture)"
		test "$arch" = amd64
		test "$(dpkg-architecture -qDEB_HOST_ARCH)" = "$arch"
		dpkg --compare-versions 1.0~rc1 lt 1.0

		w="$(mktemp -d "$PWD/dpkg-test.XXXXXX")"
		mkdir -p "$w/pkg/DEBIAN" "$w/pkg/usr/bin" "$w/src/debian"
		printf 'Package: zoi-test\nVersion: 1.0-1\nArchitecture: %s\nMaintainer: Zoi <zoi@example.org>\nDescription: A test\n' "$arch" > "$w/pkg/DEBIAN/control"
		printf '#!/bin/sh\necho zoidberg\n' > "$w/pkg/usr/bin/zoi-test"
		chmod 755 "$w/pkg/usr/bin/zoi-test"
		for compress in gzip xz zstd; do
			dpkg-deb --root-owner-group -Z"$compress" --build "$w/pkg" "$w/zoi.deb"
			test "$(dpkg-deb --field "$w/zoi.deb" Package Version)" = "$(printf 'Package: zoi-test\nVersion: 1.0-1')"
			dpkg-deb --contents "$w/zoi.deb" | grep -q '^-rwxr-xr-x root/root .* \./usr/bin/zoi-test$'
			rm -rf "$w/out"
			dpkg-deb --extract "$w/zoi.deb" "$w/out"
			test "$("$w/out/usr/bin/zoi-test")" = zoidberg
		done

		cd "$w/src"
		printf 'Source: zoi-test\nMaintainer: Zoi <zoi@example.org>\n\nPackage: zoi-test\nArchitecture: any\nDescription: A test\n' > debian/control
		printf 'libc 6 libc6 (>= 2.38)\nlibzstd 1 libzstd1\n' > debian/shlibs.local
		dpkg-shlibdeps -O --ignore-missing-info "$ROOT/usr/bin/dpkg-deb" > deps
		cat deps
		grep -q '^shlibs:Depends=.*libc6 (>= 2.38)' deps
		grep -q 'libzstd1' deps
		cd - >/dev/null

		# It installs nothing where there is no database, and makes none.
		mkdir "$w/root"
		if dpkg --root="$w/root" --force-not-root --force-script-chrootless -i "$w/zoi.deb" 2> "$w/log"; then
			echo "dpkg installed a package without a database" >&2
			exit 1
		fi
		cat "$w/log"
		grep -q 'there is no dpkg database' "$w/log"
		test -z "$(ls -A "$w/root")"
		test ! -e "$ROOT/var" && test ! -e "$ROOT/etc"
		test ! -e "$ROOT/usr/bin/update-alternatives"
		test -s "$ROOT/usr/share/man/man1/dpkg-deb.1"
		rm -rf "$w"
	]=],
		{ VER = version }
	)
	return true
end
