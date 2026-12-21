local version = ZOI.VERSION or "5.8.5"
local sha512 = "4fb7d2b086786e2d42faddc5afd48e644306a9352efed282e8c40a963e18090fdb0951f6ac0a300241001113cdae231fe1565ed8e00132b1f16afbf5d70bd598"
-- Release signing key (Lasse Collin), from upstream's published keys.
local signing_key = "3690C240CE51B4670D30AD1C38EE757D69184620"

metadata({
	name = "xz",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library and command line tools for XZ and LZMA compressed files",
	website = "https://tukaani.org/xz/",
	license = "GPL-2.0-or-later AND 0BSD AND LicenseRef-Public-Domain AND LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Lasse Collin and others",
		website = "https://tukaani.org/xz/",
	},
	bins = {
		"xz",
		"unxz",
		"xzcat",
		"lzma",
		"unlzma",
		"lzcat",
		"xzdec",
		"lzmadec",
		"xzdiff",
		"lzdiff",
		"xzcmp",
		"lzcmp",
		"xzgrep",
		"lzgrep",
		"xzegrep",
		"lzegrep",
		"xzfgrep",
		"lzfgrep",
		"xzless",
		"lzless",
		"xzmore",
		"lzmore",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's liblzma stands in for this one.
	compat = {
		libs = { "liblzma.so.5" },
		hints = { dnf = "xz-libs", apt = "liblzma5", pacman = "xz", zypper = "liblzma5" },
	},
	tags = { "c", "library", "cli", "compression" },
	sources = {
		{
			url = "https://github.com/tukaani-project/xz/releases/download/v" .. version .. "/xz-" .. version .. ".tar.xz",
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
					"zoi:@core/doxygen",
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
local opts = { check = true, env = { VER = version } }

function build()
	cmd(
		[[
		cd "xz-$VER"

		./configure \
			--prefix=/usr \
			--disable-rpath \
			--enable-doxygen \
			--disable-werror

		make -j"$(nproc)"
	]],
		opts
	)
end

function package()
	cmd(
		[[
		mkdir -p "$ROOT"

		make -C "xz-$VER" DESTDIR="$ROOT" install
	]],
		opts
	)

	-- COPYING says which parts are under which license; the rest are the
	-- license texts it refers to.
	for _, f in ipairs({ "COPYING", "COPYING.0BSD", "COPYING.GPLv2", "COPYING.GPLv3", "COPYING.LGPLv2.1" }) do
		zlicense("xz-" .. version .. "/" .. f)
	end
end

function test()
	-- Upstream's tests, as Arch Linux's check() runs them; then the staged
	-- xz compresses and restores data in the .xz and .lzma formats and
	-- tests the integrity of the result.
	cmd(
		[[
		make -C "xz-$VER" check
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		X="$ROOT/usr/bin/xz"
		"$X" --version | grep -qF "$VER"
		seq 1 20000 > xz-test.txt
		"$X" -9 -k -c xz-test.txt > xz-test.txt.xz
		"$X" -t xz-test.txt.xz
		"$X" -dc xz-test.txt.xz | cmp - xz-test.txt
		"$X" --format=lzma -c xz-test.txt | "$X" --format=lzma -dc | cmp - xz-test.txt
		rm -f xz-test.txt xz-test.txt.xz
	]],
		opts
	)
	return true
end
