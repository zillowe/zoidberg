local version = ZOI.VERSION or "8.45"
local sha512 = "91bff52eed4a2dfc3f3bfdc9c672b88e7e2ffcf3c4b121540af8a4ae8c1ce05178430aa6b8000658b9bb7b4252239357250890e20ceb84b79cdfcde05154061a"
-- The hash matches Gentoo's Manifest (sha512).
-- Release signing key (Philip Hazel), matches Arch Linux's validpgpkeys.
local signing_key = "45F68D54BBE23FB3039B46E59766E084FB0F43D8"

metadata({
	name = "pcre",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A deprecated library that implements Perl 5-style regular expressions",
	website = "https://www.pcre.org/",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Philip Hazel",
		website = "https://www.pcre.org/",
	},
	bins = {
		"pcre-config",
		"pcregrep",
		"pcretest",
	},
	provides = {
		"libpcre.so",
		"libpcre16.so",
		"libpcre32.so",
		"libpcrecpp.so",
		"libpcreposix.so",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = {
			"libpcre.so.1",
			"libpcre16.so.0",
			"libpcre32.so.0",
			"libpcrecpp.so.0",
			"libpcreposix.so.0",
		},
		hints = { pacman = "pcre" },
	},
	tags = { "c", "library", "regex" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/bzip2",
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/readline",
					"zoi:@core/tar",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/bzip2",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/readline",
			"zoi:@core/zlib",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	local tarball = "pcre-" .. version .. ".tar.bz2"
	cmd(
		[[
		fetch() {
			for base in \
				"https://downloads.sourceforge.net/project/pcre/pcre/$VER" \
				"https://sourceforge.net/projects/pcre/files/pcre/$VER"; do
				curl -sSfL --retry 3 --retry-all-errors "$base/$1" -o "$1" && return 0
			done
			return 1
		}
		fetch "pcre-$VER.tar.bz2"
		fetch "pcre-$VER.tar.bz2.sig"
		echo "$SHA512  pcre-$VER.tar.bz2" | sha512sum -c -
	]],
		opts
	)
	local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key .. ".asc"
	if not verifySignature(tarball, tarball .. ".sig", key) then
		error("bad upstream signature on " .. tarball)
	end
	-- Arch Linux's patches (H.J. Lu's Intel CET support for the JIT
	-- compiler, from PCRE2); the build system is regenerated, as the second
	-- one changes it.
	cmd(
		[[
		tar -xf "pcre-$VER.tar.bz2"
		cd "pcre-$VER"
		for p in "$PKGLUADIR"/patches/00*.patch; do
			patch -Np1 -i "$p"
		done
		autoreconf -fi
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux's PKGBUILD; the libtool edit prevents
	-- overlinking.
	cmd(
		[[
		cd "pcre-$VER"
		./configure \
			--prefix=/usr \
			--enable-unicode-properties \
			--enable-pcre16 \
			--enable-pcre32 \
			--enable-jit \
			--enable-pcregrep-libz \
			--enable-pcregrep-libbz2 \
			--enable-pcretest-libreadline
		sed -i -e 's/ -shared / -Wl,-O1,--as-needed\0/g' libtool
		make -j"$(nproc)"
	]],
		opts
	)
end

function package()
	-- Without libtool archives and static libraries (makepkg's !libtool
	-- and !staticlibs).
	cmd(
		[[
		cd "pcre-$VER"
		make DESTDIR="$ROOT" install
		find "$ROOT/usr/lib" \( -name '*.la' -o -name '*.a' \) -delete
	]],
		opts
	)

	zlicense("pcre-" .. version .. "/LICENCE", "LICENSE")
end

function test()
	-- The staged library, not one the build host may have installed.
	cmd(
		[[
		printf 'hello world\n' \
			| LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/pcregrep" -o 'w\w+' \
			| grep -qx world
	]],
		opts
	)
	return true
end
