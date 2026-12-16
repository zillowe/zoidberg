local version = ZOI.VERSION or "2.7.21"
local sha512 = "bfb75debd4423bcf50aa9188d454913243ac705c8d1372ac1f6b26acfacd963ffc03a06e4c42703354e35a04e8c414c881446c643650c6cdeae588aa0d16b0f8"
-- Release signing key (Flex Releases), published with every upstream release
-- and in the release announcement.
local signing_key = "56D664C70CC2364CF5164914B7DFE8BB6C241FED"

metadata({
	name = "flex",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A tool for generating text-scanning programs",
	website = "https://github.com/westes/flex",
	license = "BSD-3-Clause-flex",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Flex Project",
		website = "https://github.com/westes/flex",
	},
	bins = { "flex", "flex++", "lex" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libfl.so.2" },
		hints = { dnf = "libfl2", pacman = "flex" },
	},
	tags = { "c", "build-tool", "lexer" },
	sources = {
		{
			url = "https://github.com/westes/flex/releases/download/v" .. version .. "/flex-" .. version .. ".tar.gz",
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
					"zoi:@core/gettext",
					"zoi:@core/m4",
					"zoi:@core/make",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/glibc",
			"zoi:@core/m4",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function build()
	cmd(
		[[
		cd "flex-$VER"
		./configure --prefix=/usr
		# Prevent excessive overlinking due to libtool
		sed -i -e 's/ -shared / -Wl,-O1,--as-needed\0/g' libtool
		make -j"$(nproc)"
	]],
		opts
	)
end

function package()
	cmd(
		[[
		make -C "flex-$VER" DESTDIR="$ROOT" install
		ln -sf flex "$ROOT/usr/bin/lex"
	]],
		opts
	)

	zlicense("flex-" .. version .. "/COPYING", "license.txt")
end

function test()
	cmd(
		[[
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/flex" --version
	]],
		{ check = true }
	)
	return true
end
