local version = ZOI.VERSION or "2.4.9"
local sha512 = "4638016b390a0024fa0cbe14181c43a81991e4275043855397ef099b927985d175d32452fc15b06485623b9292662dd6da464b2e5def8b77b2e4e48a072ab521"
-- Release signing key (Werner Koch, dist signing 2020), matches Arch Linux's
-- validpgpkeys.
local signing_key = "6DAA6E64A76D2840571B4902528897B826403ADA"

metadata({
	name = "gnupg",
	repo = "core",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "Complete and free implementation of the OpenPGP standard",
	website = "https://www.gnupg.org/",
	license = "BSD-2-Clause AND BSD-3-Clause AND BSD-4-Clause AND CC0-1.0 AND GPL-2.0-or-later AND GPL-3.0-or-later AND LGPL-2.1-or-later AND (LGPL-3.0-or-later OR GPL-2.0-or-later) AND MIT AND Unicode-TOU",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The GnuPG Project",
		website = "https://www.gnupg.org",
	},
	bins = {
		"addgnupghome",
		"applygnupgdefaults",
		"dirmngr",
		"dirmngr-client",
		"g13",
		"g13-syshelp",
		"gpg",
		"gpg2",
		"gpg-agent",
		"gpg-card",
		"gpg-connect-agent",
		"gpg-mail-tube",
		"gpg-wks-client",
		"gpg-wks-server",
		"gpgconf",
		"gpgparsemail",
		"gpgsm",
		"gpgsplit",
		"gpgtar",
		"gpgv",
		"gpgv2",
		"kbxutil",
		"watchgnupg",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "watchgnupg" },
		hints = { dnf = "gnupg2-utils", pacman = "gnupg" },
	},
	tags = { "c", "cli", "crypto", "pgp" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bzip2",
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/gnutls",
					"zoi:@core/libassuan",
					"zoi:@core/libgcrypt",
					"zoi:@core/libgpg-error",
					"zoi:@core/libksba",
					"zoi:@core/openldap:libs",
					"zoi:@core/libusb",
					"zoi:@core/make",
					"zoi:@core/npth",
					"zoi:@core/readline",
					"zoi:@core/sqlite",
					"zoi:@core/tar",
					"zoi:@core/tpm2-tss",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/bzip2",
			"zoi:@core/glibc",
			"zoi:@core/gnutls",
			"zoi:@core/libassuan",
			"zoi:@core/libgcrypt",
			"zoi:@core/libgpg-error",
			"zoi:@core/libksba",
			"zoi:@core/libusb",
			"zoi:@core/npth",
			"zoi:@core/openldap:libs",
			"zoi:@core/pinentry",
			"zoi:@core/readline",
			"zoi:@core/sqlite",
			"zoi:@core/tpm2-tss",
			"zoi:@core/zlib",
		},
		-- Arch's optional pcsclite (scdaemon through PC/SC instead of its
		-- internal CCID driver) is left out, as are Arch's makedepends for
		-- regenerating the manual's figures (fig2dev, ImageMagick, librsvg):
		-- the release tarball ships them built, as Gentoo relies on.
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	local tarball = "gnupg-" .. version .. ".tar.bz2"
	-- The release tarball (Arch Linux builds the signed git tag; the
	-- tarball is the same release with its generated files included).
	cmd(
		[[
		fetch() {
			for base in \
				"https://www.gnupg.org/ftp/gcrypt/gnupg" \
				"https://gnupg.org/ftp/gcrypt/gnupg"; do
				curl -sSfL --retry 3 --retry-all-errors "$base/$1" -o "$1" && return 0
			done
			return 1
		}
		fetch "gnupg-$VER.tar.bz2"
		fetch "gnupg-$VER.tar.bz2.sig"
		echo "$SHA512  gnupg-$VER.tar.bz2" | sha512sum -c -
	]],
		opts
	)
	local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key .. ".asc"
	if not verifySignature(tarball, tarball .. ".sig", key) then
		error("bad upstream signature on " .. tarball)
	end
	-- Arch Linux's patches, in Arch's order: Debian's avoid-beta-warning,
	-- then the FreePG project's series (gnupg-2.4.9-freepg-1). Then the
	-- permissive licenses COPYING.other bundles, split as Arch does, and
	-- the build system regenerated, since the patches change it.
	cmd(
		[[
		tar -xf "gnupg-$VER.tar.bz2"
		cd "gnupg-$VER"
		patch -Np1 -i "$PKGLUADIR/patches/gnupg-2.4-avoid_beta_warning.patch"
		for p in "$PKGLUADIR"/patches/00*.patch; do
			patch -Np1 -i "$p"
		done

		sed -n '5, 28 p' COPYING.other > MIT.txt
		sed -n '30, 60 p' COPYING.other > BSD-4-Clause.txt
		sed -n '62, 92 p' COPYING.other > BSD-3-Clause.txt
		sed -n '95, 125 p' COPYING.other > BSD-2-Clause.txt
		sed -n '128, 160 p' COPYING.other > Unicode-TOU.txt

		./autogen.sh
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux's PKGBUILD (tpm2d is built, against
	-- tpm2-tss; large secure memory is needed for large RSA keys).
	cmd(
		[[
		cd "gnupg-$VER"
		./configure \
			--enable-g13 \
			--enable-large-secmem \
			--enable-maintainer-mode \
			--libexecdir=/usr/lib/gnupg \
			--prefix=/usr \
			--sbindir=/usr/bin \
			--sysconfdir=/etc
		make -j"$(nproc)"
	]],
		opts
	)
end

function package()
	-- As Arch Linux: gpg2/gpgv2 compatibility links, the keyboxd manual
	-- page, and Arch's systemd units. The templated (@) units go to the
	-- system manager; the rest are user units, whose sockets are enabled
	-- for every user in the vendor sockets.target.wants.
	cmd(
		[[
		cd "gnupg-$VER"
		make DESTDIR="$ROOT" install
		ln -s gpg "$ROOT/usr/bin/gpg2"
		ln -s gpgv "$ROOT/usr/bin/gpgv2"

		files="$PKGLUADIR/files"
		install -Dm644 "$files/keyboxd.8" -t "$ROOT/usr/share/man/man8/"

		systemdir="$ROOT/usr/lib/systemd"
		wantsdir="$systemdir/user/sockets.target.wants"
		install -dm755 "$wantsdir"
		for unit in "$files"/*.service "$files"/*.socket; do
			name="${unit##*/}"
			case "$name" in
				*@.*)
					install -Dm644 "$unit" -t "$systemdir/system/"
					;;
				*.socket)
					ln -s "../$name" "$wantsdir/$name"
					install -Dm644 "$unit" -t "$systemdir/user/"
					;;
				*)
					install -Dm644 "$unit" -t "$systemdir/user/"
					;;
			esac
		done
	]],
		opts
	)

	local src = "gnupg-" .. version
	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.CC0")
	zlicense(src .. "/COPYING.GPL2")
	zlicense(src .. "/COPYING.LGPL21")
	zlicense(src .. "/COPYING.LGPL3")
	zlicense(src .. "/BSD-2-Clause.txt")
	zlicense(src .. "/BSD-3-Clause.txt")
	zlicense(src .. "/BSD-4-Clause.txt")
	zlicense(src .. "/MIT.txt")
	zlicense(src .. "/Unicode-TOU.txt")
end

-- Arch Linux's gnupg.install only migrates installs older than 2.2.37-1
-- (which enabled the user sockets under /etc); no Zoi gnupg predates it, so
-- there is no hook.

function test()
	cmd([["$ROOT/usr/bin/gpg" --version]], opts)
	cmd([["$ROOT/usr/bin/gpgv" --version]], opts)
	cmd([["$ROOT/usr/bin/gpgsm" --version]], opts)
	cmd([[test -x "$ROOT/usr/lib/gnupg/tpm2daemon"]], opts)
	cmd([[test -x "$ROOT/usr/lib/gnupg/scdaemon"]], opts)
	return true
end
