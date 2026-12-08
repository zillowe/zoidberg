local version = ZOI.VERSION or "8.2.12"
local sha512 = "af175b33f85b4ba9ea5d5fd4f62e96bfafb1582a5159b6c1798bac48893969f2988e95a05666635b6dee9761bdeedbd1d7212cad5fd272a3a07daf4ec2ea5cc4"
-- Upstream publishes no signature (and Arch Linux builds the unsigned git
-- tag). The release tarball is pinned by hash; the hash matches Gentoo's
-- Manifest (sha512).

metadata({
	name = "gc",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A garbage collector for C and C++",
	website = "https://www.hboehm.info/gc/",
	git = "https://github.com/bdwgc/bdwgc",
	license = "Boehm-GC AND MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Hans-J. Boehm, Ivan Maidanski and the bdwgc contributors",
		website = "https://github.com/bdwgc/bdwgc",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libcord.so.1", "libgc.so.1", "libgccpp.so.1", "libgctba.so.1" },
		hints = { dnf = "gc", pacman = "gc" },
	},
	tags = { "c", "library", "garbage-collector" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	-- The release tarball ships the generated configure, so Arch Linux's
	-- autogen.sh (for its git checkout) is not needed.
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://github.com/bdwgc/bdwgc/releases/download/v$VER/gc-$VER.tar.gz" \
			-o "gc-$VER.tar.gz"
		echo "$SHA512  gc-$VER.tar.gz" | sha512sum -c -
		tar -xf "gc-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux's PKGBUILD; the libtool edit prevents
	-- overlinking.
	cmd(
		[[
		cd "gc-$VER"
		./configure \
			--prefix=/usr \
			--enable-cplusplus \
			--disable-static
		sed -i -e 's/ -shared / -Wl,-O1,--as-needed\0/g' libtool
		make -j"$(nproc)"
	]],
		opts
	)
end

function package()
	-- As Arch Linux: the gc(3) manual page from upstream's gc.man, and no
	-- libtool archives (makepkg's !libtool).
	cmd(
		[[
		cd "gc-$VER"
		make DESTDIR="$ROOT" install
		find "$ROOT/usr/lib" -name '*.la' -delete
		mkdir -p "$ROOT/usr/share/man/man3"
		sed 's|GC_MALLOC 1L|gc 3|g' doc/gc.man > "$ROOT/usr/share/man/man3/gc.3"
		chmod 644 "$ROOT/usr/share/man/man3/gc.3"
	]],
		opts
	)

	-- The license text upstream publishes (the tarball carries it only in
	-- README.md), as Arch Linux installs it.
	zlicense("${pkgluadir}/files/LICENSE.Boehm-GC", "LICENSE")
end

function test()
	cmd(
		[[
		test -L "$ROOT/usr/lib/libgc.so"
		test -L "$ROOT/usr/lib/libgccpp.so"
		test -f "$ROOT/usr/include/gc/gc.h"
		test -f "$ROOT/usr/lib/pkgconfig/bdw-gc.pc"
	]],
		opts
	)
	return true
end
