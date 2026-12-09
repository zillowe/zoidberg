local version = ZOI.VERSION or "5.0.3"
local sha512 = "f18dda086e5afd3f7265384ae824011cc1dbdb20c2ab5b15fb33708c4bf9038116455ae0c1c8b97556c6fcd6d98d626a13776fcf10f81d076a20150aab9f7c75"
-- Release signing key (Alexander Naumov, screen's maintainer), from the
-- GNU Savannah keyring of screen's project members. The hash matches
-- Gentoo's Manifest and Alpine Linux's APKBUILD (sha512).
local signing_key = "7832918905C6D316DFB54313898D726C87C5AFE3"

metadata({
	name = "screen",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Full-screen window manager that multiplexes a physical terminal",
	website = "https://www.gnu.org/software/screen/",
	git = "https://git.savannah.gnu.org/git/screen.git",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The GNU Screen developers",
		website = "https://www.gnu.org/software/screen/",
	},
	bins = { "screen" },
	scope = "system",
	-- System scope only: screen reads /etc/screenrc and authenticates
	-- (lock screen) through /etc/pam.d/screen. The host provides glibc,
	-- ncurses and PAM (their compat tables).
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	backup = {
		"${usrroot}/etc/screenrc",
		"${usrroot}/etc/pam.d/screen",
	},
	tags = { "c", "cli", "terminal", "multiplexer" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/libutempter",
					"zoi:@core/make",
					"zoi:@core/ncurses",
					"zoi:@core/pam",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/libutempter",
			"zoi:@core/ncurses",
			"zoi:@core/pam",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	local tarball = "screen-" .. version .. ".tar.gz"
	-- The release tarball (Arch Linux builds the git tag and so runs
	-- autoreconf; the tarball ships its configure).
	cmd(
		[[
		fetch() {
			for base in \
				"https://ftpmirror.gnu.org/gnu/screen" \
				"https://mirrors.kernel.org/gnu/screen" \
				"https://ftp.gnu.org/gnu/screen"; do
				curl -sSfL --retry 3 --retry-all-errors "$base/$1" -o "$1" && return 0
			done
			return 1
		}
		fetch "screen-$VER.tar.gz"
		fetch "screen-$VER.tar.gz.sig"
		echo "$SHA512  screen-$VER.tar.gz" | sha512sum -c -
	]],
		opts
	)
	local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key .. ".asc"
	if not verifySignature(tarball, tarball .. ".sig", key) then
		error("bad upstream signature on " .. tarball)
	end
	cmd([[tar -xf "screen-$VER.tar.gz"]], opts)
end

function build()
	-- Options follow Arch Linux's PKGBUILD: PAM, utmp through libutempter,
	-- and PTYs owned by the tty group (GID 5, from systemd's sysusers) with
	-- mode 0620, not world-writable (CVE-2025-46803). Arch builds serially
	-- (!makeflags).
	cmd(
		[[
		cd "screen-$VER"
		./configure \
			--prefix=/usr \
			--mandir=/usr/share/man \
			--infodir=/usr/share/info \
			--enable-colors256 \
			--enable-pam \
			--enable-rxvt_osc \
			--enable-utmp \
			--enable-telnet \
			--with-pty-group=5 \
			--with-pty-mode=0620 \
			--with-sys-screenrc=/etc/screenrc
		make -j1
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "screen-$VER"
		make -j1 DESTDIR="$ROOT" install
		# As Arch Linux: no setuid bit (which disables multi-user mode).
		chmod 755 "$ROOT/usr/bin/screen-$VER"

		install -Dm644 "$PKGLUADIR/files/screen.pam" "$ROOT/etc/pam.d/screen"
		install -Dm644 etc/etcscreenrc "$ROOT/etc/screenrc"
		install -Dm644 etc/screenrc "$ROOT/etc/skel/.screenrc"
		rm -f "$ROOT/usr/share/info/dir"
	]],
		opts
	)

	zlicense("screen-" .. version .. "/COPYING")
end

function test()
	cmd(
		[[
		# screen -v exits non-zero after printing its version.
		"$ROOT/usr/bin/screen" -v >screen-version.txt || true
		grep -qF "Screen version $VER" screen-version.txt
		rm screen-version.txt
		test ! -u "$ROOT/usr/bin/screen-$VER"
	]],
		opts
	)
	return true
end
