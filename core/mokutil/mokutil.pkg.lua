local version = ZOI.VERSION or "0.7.2"
local sh = REQUIRE("sh")
local sha512 =
	"cdab37f86191c009b8264f065c3ca8ca051d8c1366191dca4c142d4146a0f7b7614cb17e53b6a8ca6fde0462bc113d4a1a751673b755eea0b3ed6e90da507f5a"
-- mokutil publishes no signed release tarball (Arch Linux builds the git
-- tag), so this is GitHub's archive of the tag. The hash matches Gentoo's
-- Manifest (sys-boot/mokutil).

-- As Arch Linux builds it, with the same two patches: upstream's removal of
-- the unused int_to_b64() (patches/0001, commit ea98ef56, which Arch
-- cherry-picks; GCC 15 rejects its table) and Fedora's OpenSSL 4 fix
-- (patches/0002, the file Arch downloads, checked against Arch's b2sum).
-- OpenSSL 4.1's deprecations stay warnings (--disable-strict), as in Arch.
-- Upstream has no test suite, and mokutil needs EFI variables (and shim)
-- to do anything.

metadata({
	name = "mokutil",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Shim Machine Owner Key management tool",
	website = "https://github.com/lcp/mokutil",
	git = "https://github.com/lcp/mokutil",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Gary Lin and the mokutil contributors",
		website = "https://github.com/lcp/mokutil",
	},
	bins = { "mokutil" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		commands = { "mokutil" },
		hints = { dnf = "mokutil", pacman = "mokutil", apt = "mokutil" },
	},
	tags = { "c", "cli", "efi", "secure-boot", "boot" },
	sources = {
		{
			url = "https://github.com/lcp/mokutil/archive/refs/tags/" .. version .. ".tar.gz",
			name = "mokutil-" .. version .. ".tar.gz",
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
					"zoi:@core/efivar",
					"zoi:@core/gcc",
					"zoi:@core/keyutils",
					"zoi:@core/libxcrypt",
					"zoi:@core/make",
					"zoi:@core/openssl",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/efivar",
			"zoi:@core/glibc",
			"zoi:@core/keyutils",
			"zoi:@core/libxcrypt",
			"zoi:@core/openssl",
		},
	},
})

local src = "mokutil-" .. version

function prepare()
	sh.run(
		[[
		cd "$SRC"
		patch -Np1 -i "$PKGLUADIR/patches/0001-remove-unused-int_to_b64.patch"
		patch -Np1 -i "$PKGLUADIR/patches/0002-fix-openssl-4.0-compatibility.patch"
		autoreconf -f -i
	]],
		{ SRC = src }
	)
end

function build()
	sh.run(
		[[
		cd "$SRC"
		./configure \
			--disable-strict \
			--prefix=/usr \
			--sbindir=/usr/bin \
			--sysconfdir=/etc
		make
	]],
		{ SRC = src }
	)
end

function package()
	sh.run([[make -C "$SRC" DESTDIR="$ROOT" install]], { SRC = src })
	zlicense(src .. "/COPYING")
	zdoc(src .. "/README.md")
end

function test()
	-- Without EFI variables mokutil can only print its version; then its
	-- manual page and Bash completion.
	sh.run(
		[[
		test "$("$ROOT/usr/bin/mokutil" --version)" = "$VER"
		ls "$ROOT"/usr/share/man/man1/mokutil.1* >/dev/null
		test -f "$ROOT/usr/share/bash-completion/completions/mokutil"
	]],
		{ VER = version }
	)
	return true
end
