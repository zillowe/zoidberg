-- NOTE: libtool must be rebuilt (revision bump) with each new GCC version.
local version = ZOI.VERSION or "2.6.2"
local sha512 = "7517648aaa704a87a35ce23c47dd6415c1ac81056aadb076960cd93c0ee31c431ab95aa85a4cc1eaaee1dcf860a90898fb6514f0bb4aa70b940757c8301260cf"
-- Release signing key (Ileana Dumitrescu), from upstream's keyring.
local signing_key = "FA26CA784BE188927F22B99F6570EA01146F7354"

metadata({
	name = "libtool",
	repo = "core",
	version = version,
	revision = "7",
	debug = { sub_package = true },
	description = "A generic library support script",
	website = "https://www.gnu.org/software/libtool",
	license = "GPL-2.0-or-later WITH Libtool-exception AND LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Free Software Foundation",
		website = "https://www.fsf.org",
	},
	bins = { "libtool", "libtoolize" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libltdl.so.7" },
		hints = { dnf = "libtool-ltdl", pacman = "libtool" },
	},
	tags = { "shell", "build-tool", "autoconf" },
	sources = {
		{
			url = {
				"https://ftpmirror.gnu.org/gnu/libtool/libtool-" .. version .. ".tar.xz",
				"https://mirrors.kernel.org/gnu/libtool/libtool-" .. version .. ".tar.xz",
				"https://ftp.gnu.org/gnu/libtool/libtool-" .. version .. ".tar.xz",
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
					-- Arch packaging assumes the base-devel group
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/gcc",
					"zoi:@core/m4",
					"zoi:@core/make",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/glibc",
			"zoi:@core/tar",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function prepare()
	-- prepare() runs again for every sub-package in the same build
	-- directory; download, verify and unpack only once.
	if UTILS.FS.exists(BUILD_DIR .. "/.zoi-prepared") then
		return
	end
	-- Parlex builds no 32-bit libltdl (Arch Linux's lib32-libltdl).
	cmd(
		[[
		touch "$BUILD_DIR/.zoi-prepared"
	]],
		opts
	)
end

function build()
	-- build() runs again for every sub-package in the same build directory;
	-- the first run builds everything, the later ones have nothing to do.
	if UTILS.FS.exists(BUILD_DIR .. "/.zoi-built") then
		return
	end
	cmd(
		[[
		cd "libtool-$VER"
		./configure \
			--prefix=/usr \
			lt_cv_sys_lib_dlsearch_path_spec="/usr/lib /usr/lib32"
		make -j"$(nproc)"
		touch "$BUILD_DIR/.zoi-built"
	]],
		opts
	)
end

function package()
	cmd(
		[[
		make -C "libtool-$VER" DESTDIR="$ROOT" install
	]],
		opts
	)
	zlicense("libtool-" .. version .. "/COPYING")
	-- libltdl is LGPL-2.1-or-later.
	zlicense("libtool-" .. version .. "/libltdl/COPYING.LIB")
end

function test()
	cmd(
		[[
		"$ROOT/usr/bin/libtool" --version | grep -q "$VER"
	]],
		opts
	)
	return true
end
