local version = ZOI.VERSION or "7.1.0"
local meson = REQUIRE("meson")
local sh = REQUIRE("sh")
-- pacman's release tarball. Its signature by Allan McRae (key
-- 6645B0A8C7005E78DB1D7864F99FFE0FEAE999BD, in Arch Linux's validpgpkeys)
-- was checked against this file.
local sha512 =
	"a3f0121a2243e638bde7a845a354e7fdf011b0c82d8d7cc899bd41e9063f244699f06893ba4db30b09b23562604c2abdadddb5ad2d8b12e1887ef07ffd79d549"

-- Only makepkg out of pacman, for making Arch Linux packages and .SRCINFO
-- files on systems that do not use pacman; Debian packages it separately
-- too. No pacman, pacman-conf, repo-add or libalpm. What makepkg asks
-- pacman for is dependencies, so building needs --nodeps (it says so
-- itself); --printsrcinfo, --geninteg and --source --nodeps ask nothing.
--
-- With Arch Linux's configuration (files/, from its pacman package
-- 7.1.0.r9.g54d9411-4), not upstream's example: the packages are for its
-- users, and get its compiler flags and .pkg.tar.zst. Its one patch to
-- makepkg is applied too (patches/0001).

metadata({
	name = "makepkg",
	repo = "main",
	version = version,
	revision = "1",
	description = "Arch Linux's tool for building packages from a PKGBUILD, without pacman",
	website = "https://pacman.archlinux.page/",
	git = "https://gitlab.archlinux.org/pacman/pacman",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Pacman Development Team",
		website = "https://pacman.archlinux.page/",
	},
	bins = { "makepkg" },
	backup = {
		"${usrroot}/etc/makepkg.conf",
		"${usrroot}/etc/makepkg.conf.d/fortran.conf",
		"${usrroot}/etc/makepkg.conf.d/rust.conf",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		commands = { "makepkg" },
		hints = { dnf = "pacman", pacman = "pacman", apt = "makepkg" },
	},
	tags = { "arch-linux", "aur", "packaging", "cli", "bash" },
	sources = {
		{
			url = "https://gitlab.archlinux.org/-/project/19637/uploads/f7f47e176b9ad29a31a0704e5df8fc38/pacman-"
				.. version
				.. ".tar.xz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/asciidoc",
					"zoi:@core/bash",
					"zoi:@core/docbook/xml",
					"zoi:@core/docbook/xsl",
					"zoi:@core/file",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/libarchive",
					"zoi:@core/libxslt",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/openssl",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			-- strip and objcopy
			"zoi:@core/binutils",
			"zoi:@core/bzip2",
			"zoi:@core/coreutils",
			"zoi:@core/curl",
			-- the configuration has debug packages on
			"zoi:@core/debugedit",
			"zoi:@core/fakeroot",
			"zoi:@core/file",
			"zoi:@core/findutils",
			"zoi:@core/gawk",
			"zoi:@core/gettext",
			"zoi:@core/grep",
			"zoi:@core/gzip",
			-- bsdtar
			"zoi:@core/libarchive",
			"zoi:@core/sed",
			"zoi:@core/xz",
			"zoi:@core/zstd",
		},
		optional = {
			"zoi:@core/gcc: builds C and C++ sources",
			"zoi:@core/git: fetches git sources",
			"zoi:@core/gnupg: verifies signed sources and signs packages",
			"zoi:@core/lz4: packages compressed with lz4",
			"zoi:@core/lzip: packages compressed with lzip",
			"zoi:@core/make: builds most sources",
			"zoi:@core/rsync: fetches rsync:// sources",
		},
	},
	-- The staged makepkg builds a package in test().
	test = {
		required = {
			"zoi:@core/binutils",
			"zoi:@core/curl",
			"zoi:@core/debugedit",
			"zoi:@core/fakeroot",
			"zoi:@core/gawk",
			"zoi:@core/gzip",
			"zoi:@core/util-linux",
			"zoi:@core/zstd",
		},
	},
})

local src = "pacman-" .. version

function prepare()
	sh.run(
		[[
		for patch in "$PKGLUADIR"/patches/*.patch; do
			patch -d "$SRC" -Np1 -i "$patch"
		done
	]],
		{ SRC = src }
	)
end

function build()
	-- Meson builds pacman along, without what only it would need.
	meson.setup(src, "build", {
		"-Dcurl=disabled",
		"-Ddoc=enabled",
		"-Ddoxygen=disabled",
		"-Dgpgme=disabled",
		"-Dscriptlet-shell=/usr/bin/bash",
	})
	meson.compile("build")
end

function package()
	sh.run(
		[[
		meson install -C build --quiet --destdir "$PWD/stage"
		install -Dm755 -t "$ROOT/usr/bin" stage/usr/bin/makepkg
		# Whichever bash the build found.
		sed -i '1s|^#!.*bash|#!/usr/bin/bash|' "$ROOT/usr/bin/makepkg"
		mkdir -p "$ROOT/usr/share"
		cp -a stage/usr/share/makepkg "$ROOT/usr/share/"
		install -Dm644 -t "$ROOT/usr/share/man/man5" stage/usr/share/man/man5/{BUILDINFO,PKGBUILD,makepkg.conf}.5
		install -Dm644 -t "$ROOT/usr/share/man/man8" stage/usr/share/man/man8/makepkg.8
		(cd stage && find usr/share/locale -name pacman-scripts.mo -exec install -Dm644 {} "$ROOT/{}" \;)

		install -Dm644 "$PKGLUADIR/files/makepkg.conf" "$ROOT/etc/makepkg.conf"
		install -Dm644 -t "$ROOT/etc/makepkg.conf.d" "$PKGLUADIR"/files/{fortran,rust}.conf

		# pacman's completions, for makepkg alone.
		mkdir -p "$ROOT/usr/share/bash-completion/completions" "$ROOT/usr/share/zsh/site-functions"
		sed -e '/^complete -F _pacman/d' stage/usr/share/bash-completion/completions/pacman \
			> "$ROOT/usr/share/bash-completion/completions/makepkg"
		sed -e '1s/.*/#compdef makepkg/' stage/usr/share/zsh/site-functions/_pacman \
			> "$ROOT/usr/share/zsh/site-functions/_makepkg"
	]]
	)
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's test of the option parser (the others are pacman's). Then
	-- the staged makepkg, without pacman: a .SRCINFO, and a package with its
	-- debug package. It refuses to run as root, as builds do: it runs as
	-- another user, in a user namespace where the kernel lets one be made.
	sh.run([=[
		meson test -C build --print-errorlogs parseopts_test.sh

		grep -qx 'complete -F _makepkg makepkg' "$ROOT/usr/share/bash-completion/completions/makepkg"
		test -s "$ROOT/usr/share/man/man8/makepkg.8"
		test -s "$ROOT/usr/share/locale/de/LC_MESSAGES/pacman-scripts.mo"

		w="$(mktemp -d "$PWD/makepkg-test.XXXXXX")"
		cat > "$w/zoi-test.c" <<'EOF'
#include <stdio.h>
int main(void) { puts("zoidberg"); return 0; }
EOF
		cat > "$w/PKGBUILD" <<EOF
pkgname=zoi-test
pkgver=1.0
pkgrel=1
pkgdesc="A test"
arch=(x86_64)
url="https://example.org"
license=(MIT)
depends=(glibc)
makedepends=(zoi-not-installed)
source=(zoi-test.c)
sha256sums=($(sha256sum "$w/zoi-test.c" | cut -d' ' -f1))
build() { gcc \$CPPFLAGS \$CFLAGS \$LDFLAGS zoi-test.c -o zoi-test; }
package() { install -D zoi-test "\$pkgdir/usr/bin/zoi-test"; }
EOF
		mkdir "$w/home"
		cat > "$w/run" <<'EOF'
set -eu
export MAKEPKG_LIBRARY="$ROOT/usr/share/makepkg" HOME="$PWD/home" LC_ALL=C PACMAN=zoi-no-pacman
makepkg="$ROOT/usr/bin/makepkg --config $ROOT/etc/makepkg.conf"
$makepkg --printsrcinfo > SRCINFO
if $makepkg 2> log; then
	echo "dependencies were not checked" >&2
	exit 1
fi
grep -q 'zoi-no-pacman' log
$makepkg --nodeps --noconfirm 2>&1 | tee log
if grep 'command not found' log; then exit 1; fi
EOF
		as=
		if [ "$(id -u)" = 0 ]; then
			as="unshare --map-user=65534 --map-group=65534"
			if ! $as true; then
				chown -R 65534:65534 "$w"
				as="setpriv --reuid=65534 --regid=65534 --clear-groups"
			fi
		fi
		(cd "$w" && export ROOT && $as bash run)

		cat "$w/SRCINFO"
		grep -q '^pkgbase = zoi-test$' "$w/SRCINFO"
		grep -q 'makedepends = zoi-not-installed$' "$w/SRCINFO"
		p="$w/zoi-test-1.0-1-x86_64.pkg.tar.zst"
		mkdir "$w/out"
		bsdtar -xf "$p" -C "$w/out"
		test "$("$w/out/usr/bin/zoi-test")" = zoidberg
		grep -qx 'depend = glibc' "$w/out/.PKGINFO"
		grep -qx 'buildtool = makepkg' "$w/out/.BUILDINFO"
		test -f "$w/out/.MTREE"
		# fakeroot: the files belong to root.
		bsdtar -tvf "$p" --numeric-owner | grep -q '^-rwxr-xr-x *[0-9]* *0 *0 .*usr/bin/zoi-test$'
		bsdtar -tf "$w/zoi-test-debug-1.0-1-x86_64.pkg.tar.zst" | grep -q '^usr/lib/debug/usr/bin/zoi-test.debug$'
		rm -rf "$w"
	]=])
	return true
end
