local version = ZOI.VERSION or "26.06"
local sha512 = "fba4d4b8630d2501fd53a1709231623a1a5d365128eb084ca8ab9aa9f9e04dccf8d97bc47ef50e63a7cf1281e677c43c47c2ee70a706dc67d3def9cfb1761bea"
-- Upstream publishes no signatures. The release source is pinned by hash,
-- which matches Arch Linux's PKGBUILD (sha512 and b2). Its tarball is named
-- after the version without the dot (7z2606-src.tar.xz) and has no
-- top-level directory.
local flatver = string.gsub(version, "%.", "")

metadata({
	name = "7zip",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "File archiver for extremely high compression",
	website = "https://www.7-zip.org",
	git = "https://github.com/ip7z/7zip",
	license = "LGPL-2.1-or-later AND LicenseRef-UnRAR AND BSD-3-Clause AND BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Igor Pavlov",
		website = "https://www.7-zip.org",
	},
	bins = { "7z", "7za", "7zr" },
	provides = { "p7zip" },
	scope = "system",
	-- Portable: it needs only glibc and the GCC runtime, which the host
	-- provides (their compat tables). In user or project scope it goes into
	-- the store.
	scopes = { "system", "user", "project" },
	platforms = { "linux-amd64" },
	types = { "source" },
	tags = { "cpp", "cli", "archive", "compression" },
	sources = {
		{
			url = "https://github.com/ip7z/7zip/releases/download/" .. version .. "/7z" .. flatver .. "-src.tar.xz",
			sha512 = sha512,
			extract = false,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/make",
					-- Assembles the x86-64 optimised codecs (MY_ASM=uasm).
					"zoi:@core/uasm",
				},
			},
		},
	},
	runtime = {
		required = {
			-- /usr/bin/7z, 7za and 7zr are sh wrappers.
			"zoi:@core/bash",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
		},
	},
})

-- Where package() stages files: the system root in system scope; in user or
-- project scope the package's store directory (Zoi puts shims in front of
-- the programs there).
local function stage_root()
	if ZOI.scope == "system" then
		return LOCATION.ROOT
	end
	return LOCATION.PKGSTORE
end

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = {
	check = true,
	env = { VER = version, FLATVER = flatver },
}

function prepare()
	cmd(
		[[
		mkdir -p "7zip-$VER"
		tar -xf "7z$FLATVER-src.tar.xz" -C "7zip-$VER"
	]],
		opts
	)
end

function build()
	-- As Arch Linux's PKGBUILD on x86_64: the full 7z with its format
	-- plugin, the standalone 7za and 7zr, the console SFX module, with the
	-- uasm-assembled codecs, unstripped (Zoi strips and splits debug info).
	-- Deviation: upstream's -Werror is dropped (CFLAGS_WARN_WALL keeps its
	-- -Wall -Wextra), since newer GCC releases add warnings (GCC 16:
	-- -Warray-bounds in ProgressUtils.h) that would otherwise fail the build.
	cmd(
		[[
		cd "7zip-$VER"
		for component in Bundles/Alone Bundles/Alone7z Bundles/Format7zF Bundles/SFXCon UI/Console; do
			make -C "CPP/7zip/$component" -f ../../cmpl_gcc.mak \
				PLATFORM=x64 IS_X64=1 MY_ASM=uasm USE_ASM=1 \
				LFLAGS_STRIP= \
				CFLAGS_WARN_WALL="-Wall -Wextra" \
				CC="cc ${CPPFLAGS:-} ${CFLAGS:-} ${LDFLAGS:-}" \
				CXX="g++ ${CPPFLAGS:-} ${CXXFLAGS:-} ${LDFLAGS:-}"
		done
	]],
		opts
	)
end

function package()
	-- Known once there is a staging area, so not when the recipe is loaded.
	opts.env.DEST = stage_root()
	-- As Arch Linux: the programs live in /usr/lib/7zip (7z finds 7z.so
	-- next to itself) behind small wrappers in /usr/bin.
	cmd(
		[[
		cd "7zip-$VER"
		install -Dt "$DEST/usr/lib/7zip" \
			CPP/7zip/Bundles/Alone/b/g/7za \
			CPP/7zip/Bundles/Alone7z/b/g/7zr \
			CPP/7zip/Bundles/Format7zF/b/g/7z.so \
			CPP/7zip/UI/Console/b/g/7z
		install -D CPP/7zip/Bundles/SFXCon/b/g/7zCon "$DEST/usr/lib/7zip/7zCon.sfx"

		# The wrappers find the programs next to themselves, in the system
		# or in the package store.
		for prog in 7za 7zr 7z; do
			printf '#!/bin/sh\nexec "$(dirname "$(readlink -f "$0")")/../lib/7zip/%s" "$@"\n' "$prog" |
				install -D /dev/stdin "$DEST/usr/bin/$prog"
		done
	]],
		opts
	)

	zlicense("7zip-" .. version .. "/DOC/License.txt")
	zlicense("7zip-" .. version .. "/DOC/unRarLicense.txt")
end

function test()
	-- The /usr/bin wrappers point at the installed location, so the staged
	-- programs are run directly.
	cmd(
		[[
		mkdir -p 7z-test
		echo 'Zoidberg 7-Zip test' > 7z-test/hello.txt
		"$ROOT/usr/lib/7zip/7z" a -bd 7z-test.7z 7z-test >/dev/null
		"$ROOT/usr/lib/7zip/7z" t -bd 7z-test.7z | grep -q 'Everything is Ok'
		"$ROOT/usr/lib/7zip/7zr" l 7z-test.7z | grep -q 'hello.txt'
		"$ROOT/usr/lib/7zip/7za" l 7z-test.7z | grep -q 'hello.txt'
		# The wrapper finds the program relative to itself.
		"$ROOT/usr/bin/7z" l 7z-test.7z | grep -q 'hello.txt'
		rm -r 7z-test 7z-test.7z
	]],
		opts
	)
	return true
end
