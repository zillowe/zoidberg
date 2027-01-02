local version = ZOI.VERSION or "5.9.3"
-- Upstream's release tarball; the hash matches Alpine Linux's APKBUILD
-- (sha512). It is signed by Oliver Kiddle's Ed448 key, in zsh.org's
-- zsh-keyring.asc (9F4EC7A0A204BF615341F1560EE22DA76A334BEAC2C2BBF3E883D5EC4E9C91F4),
-- an OpenPGP v5 key that only GnuPG reads, so the signature is not checked
-- here; the hash is of a tarball that GnuPG verified.
local sha512 =
	"161c1c1c47f4038a50228db82d34d709ce9cd670c0f3074214cdf9d8ba6d7c655792b06f5650d11a5bdd4e301e74c0cf77f56f768fa67fe2da76b423052b8543"

metadata({
	name = "zsh",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A very advanced and programmable command interpreter (shell) for UNIX",
	website = "https://www.zsh.org/",
	git = "https://sourceforge.net/p/zsh/code/ci/master/tree/",
	-- Arch Linux lists "custom". LICENCE is the MIT-Modern-Variant licence;
	-- a few completion functions say otherwise in their headers (_darcs:
	-- GPL-2.0-or-later, _qdbus: GPLv2).
	license = "MIT-Modern-Variant AND GPL-2.0-or-later AND GPL-2.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Zsh Development Group",
		website = "https://www.zsh.org/",
	},
	bins = { "zsh" },
	scope = "system",
	-- Portable, in system scope only: zsh loads its modules from the
	-- /usr/lib/zsh it was configured with, which the package store is not.
	-- The host provides glibc, gdbm, libcap, ncurses and pcre2 (their compat
	-- tables).
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	backup = {
		"${usrroot}/etc/zsh/zprofile",
		"${usrroot}/etc/zsh/zshrc",
	},
	tags = { "c", "shell", "zsh" },
	sources = {
		{
			url = {
				"https://www.zsh.org/pub/zsh-" .. version .. ".tar.xz",
				"https://downloads.sourceforge.net/project/zsh/zsh/" .. version .. "/zsh-" .. version .. ".tar.xz",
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
					-- autoconf and automake for autoreconf
					"zoi:@core/gcc",
					"zoi:@core/gdbm",
					"zoi:@core/libcap",
					"zoi:@core/make",
					"zoi:@core/ncurses",
					"zoi:@core/pcre2",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gdbm",
			"zoi:@core/glibc",
			"zoi:@core/libcap",
			"zoi:@core/ncurses",
			"zoi:@core/pcre2",
		},
	},
})

-- As Arch Linux's zsh.install: zsh is listed in /etc/shells while installed.
hooks({
	post_install = {
		"[ -f /etc/shells ] && grep -qe '^/bin/zsh$' /etc/shells || echo '/bin/zsh' >> /etc/shells",
		"[ -f /etc/shells ] && grep -qe '^/usr/bin/zsh$' /etc/shells || echo '/usr/bin/zsh' >> /etc/shells",
	},
	post_upgrade = {
		"[ -f /etc/shells ] && grep -qe '^/bin/zsh$' /etc/shells || echo '/bin/zsh' >> /etc/shells",
		"[ -f /etc/shells ] && grep -qe '^/usr/bin/zsh$' /etc/shells || echo '/usr/bin/zsh' >> /etc/shells",
	},
	pre_remove = {
		"[ ! -f /etc/shells ] || sed -i -r '/^(\\/usr)?\\/bin\\/zsh$/d' /etc/shells",
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function prepare()
	-- As Arch Linux: Linux paths in completions and no completions for
	-- other systems. Arch also regenerates the documentation with yodl;
	-- as Gentoo, the man pages the release ships are installed instead.
	cmd(
		[[
		cd "zsh-$VER"

		sed -i 's#/usr/share/keymaps#/usr/share/kbd/keymaps#g' Completion/Unix/Command/_loadkeys
		sed -i 's#/usr/share/misc/usb.ids#/usr/share/hwdata/usb.ids#g' Completion/Linux/Command/_lsusb

		for fpath in AIX BSD Cygwin Darwin Debian Mandriva openSUSE Redhat Solaris; do
			rm -rf "Completion/$fpath"
			sed "s#\s*Completion/$fpath/\*/\*##g" -i Src/Zle/complete.mdd
		done
		rm Completion/Linux/Command/_pkgtool

		autoreconf -fi
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux's PKGBUILD, including its test suite. Arch's
	-- zsh-doc split (info, HTML and PDF manuals) needs TeX and is not built.
	cmd(
		[[
		cd "zsh-$VER"
		# ncurses' term.h defines names that pcre2.h uses: PCRE's comes first.
		sed -i '0,/^#include/s//#define PCRE2_CODE_UNIT_WIDTH 8\n#include <pcre2.h>\n&/' Src/Modules/pcre.c
		./configure \
			--prefix=/usr \
			--docdir=/usr/share/doc/zsh \
			--htmldir=/usr/share/doc/zsh/html \
			--enable-etcdir=/etc/zsh \
			--enable-zshenv=/etc/zsh/zshenv \
			--enable-zlogin=/etc/zsh/zlogin \
			--enable-zlogout=/etc/zsh/zlogout \
			--enable-zprofile=/etc/zsh/zprofile \
			--enable-zshrc=/etc/zsh/zshrc \
			--enable-maildir-support \
			--with-term-lib='ncursesw' \
			--enable-multibyte \
			--enable-function-subdirs \
			--enable-fndir=/usr/share/zsh/functions \
			--enable-scriptdir=/usr/share/zsh/scripts \
			--with-tcsetpgrp \
			--enable-pcre \
			--enable-gdbm \
			--enable-cap \
			--enable-zsh-secure-free
		make
		# The privileged mode's test drops root and loads modules from here:
		# the build directory is closed to other users.
		chmod a+x ..
		HOME="$PWD" make check
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "zsh-$VER"
		make DESTDIR="$ROOT/" install
		install -Dm644 "$PKGLUADIR/files/zprofile" "$ROOT/etc/zsh/zprofile"
		# Loads Zoi's command-not-found handler in interactive shells.
		install -Dm644 "$PKGLUADIR/files/zshrc" "$ROOT/etc/zsh/zshrc"
	]],
		opts
	)

	zlicense("zsh-" .. version .. "/LICENCE", "LICENSE")
end

function test()
	-- The staged modules are found through module_path.
	cmd(
		[[
		"$ROOT/usr/bin/zsh" --version | grep -q "zsh $VER"
		"$ROOT/usr/bin/zsh" -f -c '
			module_path=("'"$ROOT"'"/usr/lib/zsh/*(N/))
			zmodload zsh/pcre zsh/cap zsh/db/gdbm zsh/datetime
			pcre_compile "^z(o+)idberg$" && pcre_match zooidberg
			(( 6 * 7 == 42 ))
		'
	]],
		opts
	)
	return true
end
