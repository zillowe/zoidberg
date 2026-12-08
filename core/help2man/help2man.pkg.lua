local version = ZOI.VERSION or "1.49.3"
-- The hash matches Arch Linux's PKGBUILD and Gentoo's Manifest.
local sha512 = "5f19fad1e38b0572b63ed8bfd146b717fc22dff3a26641e8b5c8431df13da9574679d9a3407da62790db8a29286694ea1bfd751cba168f475302ad31cce845cf"

-- Upstream signs releases (Brendan O'Dea, help2man's author, key
-- 87EA44D150D89615E39A3FEEF0DC8E00B28C5995; listed as a valid key by Arch
-- Linux), but the key is bound only with SHA-1 self-signatures, which Zoi's
-- verifier (Sequoia's standard policy) rejects. The pinned hash, checked as
-- above, is the trust anchor.

metadata({
	name = "help2man",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Conversion tool to create man files",
	website = "https://www.gnu.org/software/help2man/",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Brendan O'Dea",
		website = "https://www.gnu.org/software/help2man/",
	},
	bins = { "help2man" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "help2man" },
		hints = { dnf = "help2man", pacman = "help2man" },
	},
	tags = { "perl", "cli", "documentation", "man" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/perl",
					"zoi:@core/perl/locale-gettext",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/perl",
			"zoi:@core/perl/locale-gettext",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	cmd(
		[[
		fetch() {
			for base in \
				"https://ftpmirror.gnu.org/gnu/help2man" \
				"https://ftp.gnu.org/gnu/help2man"; do
				curl -sSfL --retry 3 --retry-all-errors "$base/$1" -o "${2:-$1}" && return 0
			done
			return 1
		}
		fetch "help2man-$VER.tar.xz" "help2man-$VER.tar.xz"
		echo "$SHA512  help2man-$VER.tar.xz" | sha512sum -c -
	]],
		opts
	)
	cmd([[tar -xf "help2man-$VER.tar.xz"]], opts)
end

function build()
	cmd(
		[[
		cd "help2man-$VER"
		./configure --prefix=/usr --mandir=/usr/share/man --infodir=/usr/share/info --libdir=/usr/lib
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "help2man-$VER"
		make DESTDIR="$ROOT" install
	]],
		opts
	)
	zlicense("help2man-" .. version .. "/COPYING")
end

function test()
	cmd(
		[[
		test -f "$ROOT/usr/bin/help2man"
	]],
		opts
	)
	return true
end
