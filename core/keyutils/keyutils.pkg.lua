local version = ZOI.VERSION or "1.6.3"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
local sha512 =
	"f65965b8566037078b8eeffa66c6fdbe121c8c2bea7fa5bce04cf7ba5ccc50d5b48e51f4a67ca91e4d5d9a12469e7e3eb3036c920ab25e3feba6e93b4c149cf9"
-- Upstream publishes no release tarball (only signed git tags), so this is
-- git.kernel.org's snapshot of the v<version> tag. The hash matches the one
-- Gentoo records for the same archive (sys-apps/keyutils Manifest).

-- As Arch Linux builds it, with its two patches. Upstream's tests use the
-- kernel's keyrings, which build containers commonly block (Docker's
-- seccomp profile denies keyctl); Arch runs none.

metadata({
	name = "keyutils",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Linux Key Management Utilities",
	website = "https://git.kernel.org/pub/scm/linux/kernel/git/dhowells/keyutils.git",
	license = "GPL-2.0-or-later AND LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "David Howells",
		website = "https://git.kernel.org/pub/scm/linux/kernel/git/dhowells/keyutils.git",
	},
	bins = { "keyctl", "request-key", "key.dns_resolver" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libkeyutils.so.1" },
		hints = { dnf = "keyutils-libs", pacman = "keyutils" },
	},
	backup = {
		"${usrroot}/etc/request-key.conf",
	},
	tags = { "c", "library", "cli", "kernel", "keyring" },
	sources = {
		{
			url = "https://git.kernel.org/pub/scm/linux/kernel/git/dhowells/keyutils.git/snapshot/keyutils-" .. version .. ".tar.gz",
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
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/tar",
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

local src = "keyutils-" .. version

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			# Arch Linux's patches: the binaries' /usr/bin paths in
			# /etc/request-key.conf, and a reproducible build.
			patch -Np0 -i "$PKGLUADIR/patches/request-key.conf.patch"
			patch -Np1 -i "$PKGLUADIR/patches/reproducible.patch"
		]],
			{ SRC = src }
		)
	end)
end

function build()
	sh.run(
		[[make -C "$SRC" CFLAGS="${CFLAGS:--O2 -pipe}" LDFLAGS="${LDFLAGS:-}" SBINDIR=/usr/bin BINDIR=/usr/bin]],
		{ SRC = src }
	)
end

function package()
	sh.run(
		[[make -C "$SRC" DESTDIR="$ROOT" SBINDIR=/usr/bin BINDIR=/usr/bin LIBDIR=/usr/lib USRLIBDIR=/usr/lib install]],
		{ SRC = src }
	)
	zlicense(src .. "/LICENCE.GPL")
	zlicense(src .. "/LICENCE.LGPL")
end

function test()
	-- The staged library, headers and keyctl, and request-key.conf calling
	-- programs that exist in the package (Arch's path patch).
	sh.run(
		[[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		test -e "$ROOT/usr/lib/libkeyutils.so.1"
		test -f "$ROOT/usr/include/keyutils.h"
		test -f "$ROOT/usr/lib/pkgconfig/libkeyutils.pc"
		"$ROOT/usr/bin/keyctl" --version | grep -qF "keyutils-$VER"
		conf="$ROOT/etc/request-key.conf"
		if grep -E '^[a-z]' "$conf" | grep -qE ' /s?bin/'; then exit 1; fi
		for prog in $(grep -E '^[a-z]' "$conf" | grep -oE '/usr/(s?bin|share)/[^ ]+' | sort -u); do
			case "$prog" in /usr/bin/cat) continue ;; esac
			test -x "$ROOT$prog"
		done
	]],
		{ VER = version }
	)
	return true
end
