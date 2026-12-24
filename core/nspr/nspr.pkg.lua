local version = ZOI.VERSION or "4.41"
local sha512 = "c4b622b1045e7089a58657fcf6f230f8fdb8e0b8c6f73c7200fac6d1c80bd18d348f09a8df9f3fed7867de77070e783675e865b3b5746b916e749ff8d8b2c86f"
-- Mozilla publishes unsigned release tarballs (Arch Linux builds the
-- NSPR_4_41_RTM git tag). The tarball is pinned by hash; the hash matches
-- Gentoo's Manifest (sha512).

metadata({
	name = "nspr",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Netscape Portable Runtime",
	website = "https://firefox-source-docs.mozilla.org/nspr/",
	git = "https://github.com/mozilla/nspr",
	license = "MPL-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Mozilla Foundation",
		website = "https://www.mozilla.org",
	},
	bins = { "nspr-config" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "nspr-config" },
		hints = { dnf = "nspr-devel", pacman = "nspr" },
	},
	tags = { "c", "library", "runtime", "mozilla" },
	sources = {
		{
			url = "https://archive.mozilla.org/pub/nspr/releases/v" .. version .. "/src/nspr-" .. version .. ".tar.gz",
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
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/tar",
					"zoi:@main/zip",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/glibc",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function prepare()
	-- The tarball holds the nspr tree (Arch Linux's git checkout) in its
	-- nspr/ directory. Arch Linux's patches build NSPR's atomics with GCC
	-- builtins instead of assembly (Mozilla bug 1496426); the build system
	-- is regenerated, as the second one changes configure.in.
	cmd(
		[[
		cd "nspr-$VER/nspr"
		for p in "$PKGLUADIR"/patches/00*.patch; do
			patch -Np1 -i "$p"
		done
		autoreconf -fvi
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux's PKGBUILD. With SOURCE_DATE_EPOCH set, the
	-- build time compiled into the library is that date, as in Arch Linux.
	cmd(
		[[
		cd "nspr-$VER/nspr"
		./configure \
			--prefix=/usr \
			--libdir=/usr/lib \
			--includedir=/usr/include/nspr \
			--enable-optimize \
			--disable-debug \
			--enable-64bit
		if [ -n "${SOURCE_DATE_EPOCH:-}" ]; then
			make \
				SH_NOW="${SOURCE_DATE_EPOCH}000000" \
				SH_DATE="$(date --utc --date="@$SOURCE_DATE_EPOCH" '+%Y-%m-%d %T')"
		else
			make
		fi
	]],
		opts
	)
end

function package()
	-- As Arch Linux: the mozilla-nspr pkg-config alias, without the
	-- platform headers and the error table tools only NSPR's build uses,
	-- and without static libraries (makepkg's !staticlibs).
	cmd(
		[[
		cd "nspr-$VER/nspr"
		make DESTDIR="$ROOT" install
		ln -s nspr.pc "$ROOT/usr/lib/pkgconfig/mozilla-nspr.pc"
		rm -r "$ROOT/usr/include/nspr/md"
		rm "$ROOT/usr/bin/compile-et.pl" "$ROOT/usr/bin/prerr.properties"
		find "$ROOT/usr/lib" -name '*.a' -delete
	]],
		opts
	)

	zlicense("nspr-" .. version .. "/nspr/LICENSE")
end

function test()
	-- Upstream's test programs, built and run as Arch Linux's build() and
	-- check() do (runtests.sh leaves out the ones that need the network or
	-- fail on CI machines); then the staged files.
	cmd(
		[[
		trap 'echo "failed ($?): $BASH_COMMAND" >&2' ERR
		make -C "nspr-$VER/nspr/pr/tests"
		make -C "nspr-$VER/nspr/pr/tests" runtests
		test -f "$ROOT/usr/lib/libnspr4.so"
		test -f "$ROOT/usr/include/nspr/prinit.h"
		test -L "$ROOT/usr/lib/pkgconfig/mozilla-nspr.pc"
		"$ROOT/usr/bin/nspr-config" --version | grep -Eqx "$VER(\.0)?"
	]],
		opts
	)
	return true
end
