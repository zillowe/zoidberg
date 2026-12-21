local version = ZOI.VERSION or "7.3"
local sha512 = "fb1a16df67f870e79c31f4b96d8431d9c944eb84e5aa71e9d94890417ce63047918d55620fa63bd582232c47e9b412a6f95a11a2479f53f40e92e49bc018d926"
-- Release signing key (Gavin Smith), listed in Arch Linux's validpgpkeys.
local signing_key = "EAF669B31E31E1DECBD11513DDBC579DAB37FBA9"

metadata({
	name = "texinfo",
	repo = "core",
	version = version,
	revision = "4",
	debug = { sub_package = true },
	description = "GNU documentation system for on-line information and printed output",
	website = "https://www.gnu.org/software/texinfo/",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Free Software Foundation",
		website = "https://www.fsf.org",
	},
	bins = {
		"info",
		"install-info",
		"makeinfo",
		"pdftexi2dvi",
		"pod2texi",
		"texi2any",
		"texi2dvi",
		"texi2pdf",
		"texindex",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "info" },
		hints = { dnf = "info", pacman = "texinfo" },
	},
	tags = { "perl", "cli", "documentation" },
	sources = {
		{
			url = {
				"https://ftpmirror.gnu.org/gnu/texinfo/texinfo-" .. version .. ".tar.xz",
				"https://mirrors.kernel.org/gnu/texinfo/texinfo-" .. version .. ".tar.xz",
				"https://ftp.gnu.org/gnu/texinfo/texinfo-" .. version .. ".tar.xz",
			},
			sha512 = sha512,
			sig = ".sig",
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					-- the test suite's UTF-8 locales
					"zoi:@core/glibc:locales",
					"zoi:@core/make",
					"zoi:@core/ncurses",
					"zoi:@core/perl",
					"zoi:@core/tar",
					"zoi:@core/xz",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/glibc",
			"zoi:@core/gzip",
			"zoi:@core/ncurses",
			"zoi:@core/perl",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function build()
	cmd(
		[[
		cd "texinfo-$VER"
		# xsubpp, for the Perl extension modules
		export PATH="$PATH:/usr/bin/core_perl"
		./configure --prefix=/usr
		make -j"$(nproc)"
	]],
		opts
	)
end

function package()
	cmd(
		[[
		make -C "texinfo-$VER" DESTDIR="$ROOT" install
	]],
		opts
	)

	zlicense("texinfo-" .. version .. "/COPYING")

	-- Keeps /usr/share/info/dir in sync whenever info pages change
	zcp("${pkgluadir}/hooks/texinfo-info-dir.hook.yaml", "${pkgstore}/hooks/texinfo-info-dir.hook.yaml")
end

function test()
	-- Upstream's test suite, as Arch Linux's check() runs it (makeinfo and
	-- info from the build tree). The staged makeinfo loads its Perl modules
	-- from /usr/share/texinfo, so it is not run from the staged root.
	cmd(
		[[
		export PATH="$PATH:/usr/bin/core_perl"
		make -C "texinfo-$VER" check || {
			find "texinfo-$VER" -name test-suite.log -exec grep -l '^FAIL' {} + | xargs -r tail -n 150
			exit 1
		}
		test -x "$ROOT/usr/bin/makeinfo"
		test -x "$ROOT/usr/bin/install-info"
	]],
		opts
	)
	return true
end
