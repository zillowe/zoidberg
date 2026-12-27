local version = ZOI.VERSION or "0.4.5"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
local sha512 =
	"403f2c06523f4ca5983ec669b97a5d0d3ce33d0f7cfb1d7b312357840ecd5c865ef76b11b394a5396fad859ad4693740ebe91790b9a1da9c20144c4f269c4560"
-- Release signing key (Tim Waugh, upstream's author), listed by Arch Linux.
local signing_key = "4629AFE960EC20BEC12E3104B7C20D079491EA63"

-- As Arch Linux builds it, with upstream's test suite. The kernel's
-- klp-build uses its recountdiff (@core/linux/livepatch).

metadata({
	name = "patchutils",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Programs that work on patch files (filterdiff, interdiff, lsdiff)",
	website = "https://cyberelk.net/tim/software/patchutils/",
	git = "https://github.com/twaugh/patchutils",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Tim Waugh",
		website = "https://cyberelk.net/tim/",
	},
	bins = {
		"combinediff",
		"dehtmldiff",
		"editdiff",
		"espdiff",
		"filterdiff",
		"fixcvsdiff",
		"flipdiff",
		"gitdiff",
		"gitdiffview",
		"gitshow",
		"gitshowview",
		"grepdiff",
		"interdiff",
		"lsdiff",
		"patchview",
		"recountdiff",
		"rediff",
		"splitdiff",
		"svndiff",
		"svndiffview",
		"unwrapdiff",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		commands = { "filterdiff" },
		hints = { dnf = "patchutils", pacman = "patchutils", apt = "patchutils" },
	},
	tags = { "c", "cli", "diff" },
	sources = {
		{
			url = "https://github.com/twaugh/patchutils/releases/download/"
				.. version
				.. "/patchutils-"
				.. version
				.. ".tar.xz",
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
					"zoi:@core/diffutils",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/pcre2",
					"zoi:@core/perl",
					"zoi:@core/python",
					"zoi:@core/tar",
					"zoi:@core/xz",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/diffutils",
			"zoi:@core/glibc",
			"zoi:@core/patch",
			"zoi:@core/pcre2",
			-- fixcvsdiff, recountdiff, splitdiff and unwrapdiff
			"zoi:@core/perl",
			-- patchview
			"zoi:@core/python",
		},
	},
})

local src = "patchutils-" .. version

function build()
	-- The manual pages come ready-made in the tarball.
	autotools.configure(src, { "--with-pcre2" })
	autotools.make(src)
end

function package()
	autotools.install(src)
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's test suite; then the staged recountdiff and lsdiff.
	autotools.check(src)
	sh.run(
		[[
		b="$ROOT/usr/bin"
		"$b/filterdiff" --version | grep -F "$VER"
		w="$(mktemp -d "$PWD/patchutils-test.XXXXXX")"
		cd "$w"
		printf '%s\n' '--- a/x' '+++ b/x' '@@ -1,9 +1,9 @@' ' one' '-two' '+TWO' > patch
		"$b/recountdiff" patch | grep -qxF '@@ -1,2 +1,2 @@'
		# Of two names equally short it prints the old one.
		test "$("$b/lsdiff" patch)" = a/x
		cd - >/dev/null
		rm -rf "$w"
	]],
		{ VER = version }
	)
	return true
end
