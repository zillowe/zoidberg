local version = ZOI.VERSION or "2017a"
local sha512 = "dac6bd5bb3e1d5f8918bad3eb15e08eeb3e06ae160c04ccd5619bfb0c536139ac06faa62b6856656a1bb9a7496f3148e52a5227b83e4099be6e6b93230de211d"
-- Upstream names the release 2017-a (tarball man-pages-posix-2017-a.tar.xz,
-- directory man-pages-posix-2017); the version drops the dash.
local year, rel = string.match(version, "^(%d+)(%a*)$")
year = year or "2017"
local tarver = (rel and rel ~= "") and (year .. "-" .. rel) or year
-- Upstream signs the release (key E522595B52EDA4E6BFCCCB5E856199113A35CE5E,
-- Michael Kerrisk), but the key was only bound with SHA-1 self-signatures
-- when it signed, which Zoi's verifier rejects. The signature was checked
-- with gpg when this hash was recorded, and the hash matches Arch Linux's
-- PKGBUILD (sha256); the pinned hash is the trust anchor.

metadata({
	name = "man-pages-posix",
	repo = "core",
	version = version,
	revision = "2",
	description = "POSIX.1-2017 man pages (sections 0p, 1p and 3p)",
	website = "https://www.kernel.org/doc/man-pages/",
	-- Reprinted from IEEE Std 1003.1-2017 with permission (POSIX-COPYRIGHT).
	license = "LicenseRef-man-pages-posix",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "IEEE and The Open Group (Linux man-pages project)",
		website = "https://www.kernel.org/doc/man-pages/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "documentation", "man", "posix" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/make",
					"zoi:@core/xz",
				},
			},
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { TARVER = tarver, YEAR = year, SHA512 = sha512 } }

function prepare()
	cmd(
		[[
		fetch() {
			for base in \
				"https://www.kernel.org/pub/linux/docs/man-pages/man-pages-posix" \
				"https://mirrors.edge.kernel.org/pub/linux/docs/man-pages/man-pages-posix"; do
				curl -sSfL --retry 3 --retry-all-errors "$base/$1" -o "$1" && return 0
			done
			return 1
		}
		fetch "man-pages-posix-$TARVER.tar.xz"
		echo "$SHA512  man-pages-posix-$TARVER.tar.xz" | sha512sum -c -
		tar -xf "man-pages-posix-$TARVER.tar.xz"
	]],
		opts
	)
end

function build()
	-- Nothing to build: the pages are installed as they are.
end

function package()
	-- Arch Linux installs these as part of its man-pages package; Zoidberg
	-- keeps them in their own package. As Arch: make -R.
	cmd([[make -C "man-pages-posix-$YEAR" DESTDIR="$ROOT" install -R]], opts)

	zlicense("man-pages-posix-" .. year .. "/POSIX-COPYRIGHT")
end

function test()
	cmd(
		[[
		man="$ROOT/usr/share/man"
		test -f "$man/man1p/sh.1p"
		test -f "$man/man3p/printf.3p"
		test -f "$man/man0p/stdio.h.0p"
		grep -q '^\.TH' "$man/man1p/sh.1p"
	]],
		opts
	)
	return true
end
