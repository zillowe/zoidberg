local version = ZOI.VERSION or "1.49.3"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
-- The hash matches Arch Linux's PKGBUILD and Gentoo's Manifest.
local sha512 =
	"5f19fad1e38b0572b63ed8bfd146b717fc22dff3a26641e8b5c8431df13da9574679d9a3407da62790db8a29286694ea1bfd751cba168f475302ad31cce845cf"

-- Upstream signs releases (Brendan O'Dea, help2man's author, key
-- 87EA44D150D89615E39A3FEEF0DC8E00B28C5995; listed as a valid key by Arch
-- Linux), but the key is bound only with SHA-1 self-signatures, which Zoi's
-- verifier (Sequoia's standard policy) rejects. The pinned hash, checked as
-- above, is the trust anchor.

-- As Arch Linux builds it, with the translated output through
-- Locale::gettext and the preload library for it. Upstream has no tests (Arch
-- runs none); test() generates a manual page with the staged help2man.
metadata({
	name = "help2man",
	repo = "core",
	version = version,
	revision = "2",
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
	sources = {
		{
			url = {
				"https://ftpmirror.gnu.org/gnu/help2man/help2man-" .. version .. ".tar.xz",
				"https://ftp.gnu.org/gnu/help2man/help2man-" .. version .. ".tar.xz",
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
					"zoi:@core/gcc",
					-- msgfmt, for the translations
					"zoi:@core/gettext",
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

local src = "help2man-" .. version

function build()
	-- Arch Linux's options. Translations (--enable-nls) are on by default
	-- only when msgfmt and Locale::gettext are found; asked for here so a
	-- missing one fails the build instead of dropping them.
	autotools.configure(src, {
		"--mandir=/usr/share/man",
		"--infodir=/usr/share/info",
		"--libdir=/usr/lib",
		"--enable-nls",
	})
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run([[rm -f "$ROOT/usr/share/info/dir"]])
	zlicense(src .. "/COPYING")
end

function test()
	-- A manual page for a small script, from its --help and --version, and
	-- for help2man itself; then the page renders.
	sh.run(
		[[
		h="$ROOT/usr/bin/help2man"
		"$h" --version | grep -qF "$VER"
		test -f "$ROOT/usr/lib/help2man/bindtextdomain.so"
		test -f "$ROOT/usr/share/locale/de/LC_MESSAGES/help2man.mo"
		w="$(mktemp -d "$PWD/help2man-test.XXXXXX")"
		cd "$w"
		cat > zoitool <<'SH'
#!/bin/sh
case "$1" in
--help) printf 'Usage: zoitool [OPTION]...\nDo zoi things.\n\n  -q, --quiet  say nothing\n' ;;
--version) echo 'zoitool 1.2.3' ;;
esac
SH
		chmod +x zoitool
		"$h" -N -n 'do zoi things' -o zoitool.1 ./zoitool
		grep -q '^\.TH ZOITOOL "1"' zoitool.1
		grep -q 'zoitool 1.2.3' zoitool.1
		grep -qF -- '\-\-quiet' zoitool.1
		"$h" -N -o help2man.1 "$h"
		grep -q '^\.SH NAME' help2man.1
		cd - >/dev/null
		rm -rf "$w"
	]],
		{ VER = version }
	)
	return true
end
