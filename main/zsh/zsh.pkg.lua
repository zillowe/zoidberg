local version = ZOI.VERSION or "5.9.2"
local sha512 = "40bb5eb2cf217e6bcff342fcc9314f082a5d8975abcb56897e86eba5839ddf0ec1ac3feed1e797d4c68cea22228197342916f14bb87309bbcc026a87622bc015"
-- Release signing key (dana), one of those Arch Linux lists.
local signing_key = "7CA7ECAAF06216B90F894146ACF8146CAE8CBBC4"

metadata({
	name = "zsh",
	repo = "main",
	version = version,
	revision = "3",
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
	},
	tags = { "c", "shell", "zsh" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- autoconf and automake for autoreconf
					"zoi:@core/curl",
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
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	local tarball = "zsh-" .. version .. ".tar.xz"
	cmd(
		[[
		fetch() {
			for base in \
				"https://www.zsh.org/pub" \
				"https://downloads.sourceforge.net/project/zsh/zsh/$VER"; do
				curl -sSfL --retry 3 --retry-all-errors "$base/$1" -o "$1" && return 0
			done
			return 1
		}
		fetch "zsh-$VER.tar.xz"
		fetch "zsh-$VER.tar.xz.asc"
		echo "$SHA512  zsh-$VER.tar.xz" | sha512sum -c -
	]],
		opts
	)
	local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key .. ".asc"
	if not verifySignature(tarball, tarball .. ".asc", key) then
		error("bad upstream signature on " .. tarball)
	end
	-- As Arch Linux: Linux paths in completions and no completions for
	-- other systems. Arch also regenerates the documentation with yodl;
	-- as Gentoo, the man pages the release ships are installed instead.
	cmd(
		[[
		tar -xf "zsh-$VER.tar.xz"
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
