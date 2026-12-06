local version = ZOI.VERSION or "2.57"
local sha512 = "588c158b34e0fc538f08a859822549fbd2e1f8548102bbbdea7099281ffaaf41b6d56f4f07f7333a7d714acbd6271b504dde2b24ad2e9790e93e78e6e516caa0"
-- Upstream publishes no signature; this is GitHub's archive of the v2.57r
-- tag, as Gentoo builds it. The hash matches Gentoo's Manifest. (Arch Linux
-- builds the git tag with later upstream commits cherry-picked.)

metadata({
	name = "uasm",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A free MASM-compatible assembler based on JWasm",
	website = "https://www.terraspace.co.uk/uasm.html",
	git = "https://github.com/Terraspace/UASM",
	license = "Watcom-1.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The UASM developers",
		website = "https://github.com/Terraspace/UASM",
	},
	bins = { "uasm", "uasm-nocolor" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "uasm" },
		hints = { pacman = "uasm" },
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/patch",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/sed",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512, TOP = "UASM-" .. version .. "r" } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors "https://github.com/Terraspace/UASM/archive/v${VER}r.tar.gz" -o "uasm-$VER.tar.gz"
		echo "$SHA512  uasm-$VER.tar.gz" | sha512sum -c -
	]],
		opts
	)
	cmd(
		[[
		tar -xf "uasm-$VER.tar.gz"
		# Gentoo's patches, from patches/.
		patch -d "$TOP" -Np1 -i "$PKGLUADIR/patches/0001-build-fix.patch"
		patch -d "$TOP" -Np1 -i "$PKGLUADIR/patches/0002-makefile-dep-fix.patch"
		patch -d "$TOP" -Np1 -i "$PKGLUADIR/patches/0003-bool-fix.patch"
		# As Gentoo: no stripping in the makefile.
		sed -i -e 's/ -s / /g' "$TOP/Makefile-Linux-GCC-64.mak"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "$TOP"
		# As Gentoo, with the flags it needs for current compilers.
		make -f Makefile-Linux-GCC-64.mak CFLAGS="-O2 -fcommon -Wno-error=incompatible-pointer-types -std=gnu17"
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "$TOP"
		install -D -m755 GccUnixR/uasm "$ROOT/usr/bin/uasm"
		# Arch Linux's wrapper that turns colored output off.
		install -D -m755 "$PKGLUADIR/files/uasm-nocolor" "$ROOT/usr/bin/uasm-nocolor"
		install -D -m644 -t "$ROOT/usr/share/doc/uasm" ./*.txt Doc/*.txt
	]],
		opts
	)
	zlicense("UASM-" .. version .. "r/License.txt")
end

function test()
	cmd(
		[[
		test -x "$ROOT/usr/bin/uasm"
	]],
		opts
	)
	return true
end
