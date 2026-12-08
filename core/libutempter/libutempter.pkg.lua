local version = ZOI.VERSION or "1.2.3"
local sha512 = "badd2061a3b5a400aeb485c39403840088ae537561d3b539b3f4b2de1eeddab4df6b71143b2361c96c2c8a520fc524153ca3c0672ade9ff8a3e333fa9681e77b"
-- Upstream's last release tarball is 1.2.1; later releases are only signed
-- git tags (<version>-alt1), which Arch Linux builds. This is GitHub's
-- archive of the 1.2.3-alt1 tag, pinned by hash. When the hash was pinned,
-- the tag's signature was checked with sq against Dmitry V. Levin's key
-- (296D6F29A020808E8717A8842DB5BD89A340AEB7, as Arch Linux lists) and the
-- archive's files were checked to be identical to the signed tag's tree.

metadata({
	name = "libutempter",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Interface for terminal emulators to record user sessions to utmp and wtmp files",
	website = "https://github.com/altlinux/libutempter",
	git = "https://github.com/altlinux/libutempter",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Dmitry V. Levin",
		website = "https://github.com/altlinux/libutempter",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libutempter.so.0" },
		hints = { dnf = "libutempter", pacman = "libutempter" },
		-- Where the host lacks it, Zoi (1.31+) installs only its libraries,
		-- privately (lib/zoi-private), for the programs that need them.
		private = true,
	},
	tags = { "c", "library", "terminal", "utmp" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/make",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://github.com/altlinux/libutempter/archive/refs/tags/$VER-alt1.tar.gz" \
			-o "libutempter-$VER-alt1.tar.gz"
		echo "$SHA512  libutempter-$VER-alt1.tar.gz" | sha512sum -c -
		tar -xf "libutempter-$VER-alt1.tar.gz"
	]],
		opts
	)
end

function build()
	-- As Arch Linux's PKGBUILD: upstream's plain Makefile, no options.
	cmd([[make -C "libutempter-$VER-alt1/libutempter"]], opts)
end

function package()
	-- The utempter helper is installed setgid; Arch's tmpfiles rule gives
	-- it to the utmp group (defined by systemd's sysusers basic.conf) with
	-- mode 2755.
	cmd(
		[[
		make -C "libutempter-$VER-alt1/libutempter" DESTDIR="$ROOT" install
		install -vDm644 "$PKGLUADIR/files/libutempter.tmpfiles" \
			"$ROOT/usr/lib/tmpfiles.d/libutempter.conf"
	]],
		opts
	)

	zlicense("libutempter-" .. version .. "-alt1/libutempter/COPYING")
end

function test()
	cmd(
		[[
		test -e "$ROOT/usr/lib/libutempter.so.0"
		test -x "$ROOT/usr/lib/utempter/utempter"
	]],
		opts
	)
	return true
end
