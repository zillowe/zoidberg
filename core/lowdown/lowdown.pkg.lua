local version = ZOI.VERSION or "3.2.1"
local tag = "VERSION_" .. version:gsub("%.", "_")
local sha512 = "73c7e614fc9cc5a4c441f95e9fc3b078db5456eeee5ad42212111d7837c9fe482cf34ae116e1a62eef5afc56bf98640a1f1656044c4b13aec3fe7e3622e44c87"
-- Upstream publishes no signature; this is GitHub's archive of the tag. The
-- hash matches Gentoo's Manifest and Alpine Linux's APKBUILD.

metadata({
	name = "lowdown",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A simple markdown translator",
	website = "https://kristaps.bsd.lv/lowdown/",
	git = "https://github.com/kristapsdz/lowdown",
	license = "ISC",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Kristaps Dzonsons",
		website = "https://github.com/kristapsdz/lowdown",
	},
	bins = { "lowdown", "lowdown-diff" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "liblowdown.so.5" },
		hints = { pacman = "lowdown" },
	},
	provides = { "liblowdown.so" },
	tags = { "c", "cli", "markdown" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bmake",
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/libmd",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/libmd",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512, TAG = tag, TOP = "lowdown-" .. tag } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors "https://github.com/kristapsdz/lowdown/archive/refs/tags/$TAG.tar.gz" -o "lowdown-$VER.tar.gz"
		echo "$SHA512  lowdown-$VER.tar.gz" | sha512sum -c -
	]],
		opts
	)
	cmd(
		[[
		tar -xf "lowdown-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "$TOP"
		# As Arch Linux, with BSD make.
		./configure PREFIX=/usr MANDIR=/usr/share/man
		bmake
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "$TOP"
		bmake DESTDIR="$ROOT" install install_lib_common install_shared
		libver="$(grep "^LIBVER" Makefile | sed "s/.*= //")"
		ln -sf "liblowdown.so.$libver" "$ROOT/usr/lib/liblowdown.so"
	]],
		opts
	)
	zlicense("lowdown-" .. tag .. "/LICENSE.md")
end

function test()
	cmd(
		[[
		printf '# Hi\n' | LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/lowdown" -Tman -s | grep -q '^\.SH'
	]],
		opts
	)
	return true
end
