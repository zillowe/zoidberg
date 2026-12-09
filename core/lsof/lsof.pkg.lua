local version = ZOI.VERSION or "4.99.7"
local sha512 = "1a305e2d80a590fcb02ebd4a2008c263980879bfd4f9118af4da148d45766950b2bb1503cb78a0027ac63ef4f534abd8fc1bd5d367f9f13ee64694a9c08015fa"
-- Upstream publishes unsigned release tarballs; the tarball is pinned by
-- hash, which matches Gentoo's Manifest (sha512).

metadata({
	name = "lsof",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Lists open files for running Unix processes",
	website = "https://github.com/lsof-org/lsof",
	git = "https://github.com/lsof-org/lsof",
	-- Arch Linux lists "custom"; COPYING is the lsof license.
	license = "lsof",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Victor A. Abell and the lsof-org contributors",
		website = "https://github.com/lsof-org/lsof",
	},
	bins = { "lsof" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "lsof" },
		hints = { dnf = "lsof", pacman = "lsof" },
	},
	tags = { "c", "cli", "system", "process" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					-- soelim, for the manual page.
					"zoi:@core/groff",
					"zoi:@core/libtirpc",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/libtirpc",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	-- The release tarball (Arch Linux builds GitHub's archive of the tag and
	-- so runs autoreconf; the release tarball ships its configure).
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://github.com/lsof-org/lsof/releases/download/$VER/lsof-$VER.tar.gz" \
			-o "lsof-$VER.tar.gz"
		echo "$SHA512  lsof-$VER.tar.gz" | sha512sum -c -
		tar -xf "lsof-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux's PKGBUILD, plus upstream's test suite.
	cmd(
		[[
		cd "lsof-$VER"
		./configure \
			--prefix=/usr \
			--enable-security \
			--enable-no-sock-security \
			--with-libtirpc
		make
		# Upstream's tests need a real system (IPv6 sockets, mmap'd files of
		# other processes), which the build sandbox is not; Arch Linux does not
		# run them either. test() checks the installed lsof.
	]],
		opts
	)
end

function package()
	cmd([[make -C "lsof-$VER" DESTDIR="$ROOT" install]], opts)

	zlicense("lsof-" .. version .. "/COPYING")
end

function test()
	cmd(
		[[
		# lsof -v prints its version to stderr and may exit non-zero.
		"$ROOT/usr/bin/lsof" -v >lsof-version.txt 2>&1 || true
		grep -qF "revision: $VER" lsof-version.txt
		rm lsof-version.txt
		# Lists this shell's own open files.
		"$ROOT/usr/bin/lsof" -p $$ >/dev/null
	]],
		opts
	)
	return true
end
