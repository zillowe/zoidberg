-- NOTE: libtool must be rebuilt (revision bump) with each new GCC version.
local version = ZOI.VERSION or "2.6.2"
local sha512 = "7517648aaa704a87a35ce23c47dd6415c1ac81056aadb076960cd93c0ee31c431ab95aa85a4cc1eaaee1dcf860a90898fb6514f0bb4aa70b940757c8301260cf"
-- Release signing key (Ileana Dumitrescu), from upstream's keyring.
local signing_key = "FA26CA784BE188927F22B99F6570EA01146F7354"

metadata({
	name = "libtool",
	repo = "core",
	version = version,
	revision = "6",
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
	-- Binaries of sub-packages other than the ones above.
	sub_bins = {
		lib32 = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- lib32 is Arch Linux's lib32-libltdl: the 32-bit libltdl.
	sub_packages = { "main", "lib32" },
	main_subs = { "main" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- Arch packaging assumes the base-devel group
					"pacman:base-devel",
					"pacman:autoconf",
					"pacman:automake",
					"pacman:gcc",
					"pacman:m4",
					"pacman:make",
					-- The 32-bit libltdl (lib32 sub-package)
					"pacman:lib32-gcc-libs",
					"pacman:lib32-glibc",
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
		sub_packages = {
			lib32 = {
				required = {
					"zoi:@core/glibc:lib32",
					"zoi:@core/libtool",
				},
			},
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	-- prepare() runs again for every sub-package in the same build
	-- directory; download, verify and unpack only once.
	if UTILS.FS.exists(BUILD_DIR .. "/.zoi-prepared") then
		return
	end
	local tarball = "libtool-" .. version .. ".tar.xz"
	cmd(
		[[
		fetch() {
			for base in \
				"https://ftpmirror.gnu.org/gnu/libtool" \
				"https://mirrors.kernel.org/gnu/libtool" \
				"https://ftp.gnu.org/gnu/libtool"; do
				curl -sSfL --retry 3 --retry-all-errors "$base/$1" -o "$1" && return 0
			done
			return 1
		}
		fetch "libtool-$VER.tar.xz"
		fetch "libtool-$VER.tar.xz.sig"
		echo "$SHA512  libtool-$VER.tar.xz" | sha512sum -c -
	]],
		opts
	)
	local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key .. ".asc"
	if not verifySignature(tarball, tarball .. ".sig", key) then
		error("bad upstream signature on " .. tarball)
	end
	-- As Arch Linux, the 32-bit build gets its own copy of the tree.
	cmd(
		[[
		tar -xf "libtool-$VER.tar.xz"
		cp -a "libtool-$VER" libtool32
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
		cd ..

		# 32-bit libltdl, as Arch Linux's lib32-libltdl
		cd libtool32
		export CC="gcc -m32" CXX="g++ -m32"
		./configure \
			--prefix=/usr \
			lt_cv_sys_lib_dlsearch_path_spec="/usr/lib /usr/lib32" \
			--libdir=/usr/lib32
		make -j"$(nproc)"
		touch "$BUILD_DIR/.zoi-built"
	]],
		opts
	)
end

function package(args)
	local sub = (args and args.sub) or "main"

	if sub == "main" or sub == "" then
		cmd(
			[[
			make -C "libtool-$VER" DESTDIR="$ROOT" install
		]],
			opts
		)
	elseif sub == "lib32" then
		-- Only the library, as Arch Linux. makepkg's !libtool and
		-- !staticlibs drop the libtool archive and the static library.
		cmd(
			[[
			make -C libtool32 DESTDIR="$ROOT" install-libLTLIBRARIES
			find "$ROOT/usr/lib32" \( -name '*.la' -o -name '*.a' \) -delete
		]],
			opts
		)
	end

	-- Every sub-package gets its own copy (sub-packages never share files).
	zlicense("libtool-" .. version .. "/COPYING")
	-- libltdl is LGPL-2.1-or-later.
	zlicense("libtool-" .. version .. "/libltdl/COPYING.LIB")
end

function test(args)
	local sub = (args and args.sub) or "main"

	if sub == "lib32" then
		-- A 32-bit (ELFCLASS32) libltdl.
		cmd(
			[[
			test -f "$ROOT/usr/lib32/libltdl.so.7"
			[ "$(od -An -tx1 -j4 -N1 "$ROOT/usr/lib32/libltdl.so.7" | tr -d ' ')" = 01 ]
		]],
			opts
		)
	else
		cmd(
			[[
			"$ROOT/usr/bin/libtool" --version | grep -q "$VER"
		]],
			opts
		)
	end
	return true
end
