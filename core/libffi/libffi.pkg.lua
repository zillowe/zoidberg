local version = ZOI.VERSION or "3.8.3"
local sha512 = "893b89cb647e2b7384fd75261513124b594637e7c9e228e9797cb9dda70f35516b8797e7240ab4d4c27c9dc64243b76bcf2287f34174572a8a9d738f1f4f0cc4"
-- Upstream publishes release tarballs without signatures; the hash below
-- matches the SHA-256 GitHub records for the release asset.

metadata({
	name = "libffi",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Portable foreign function interface library",
	website = "https://sourceware.org/libffi/",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Anthony Green",
		website = "https://sourceware.org/libffi/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libffi.so.8" },
		hints = { dnf = "libffi", pacman = "libffi" },
	},
	tags = { "c", "library", "ffi" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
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
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	local tarball = "libffi-" .. version .. ".tar.gz"
	cmd(
		[[
		fetch() {
			for base in \
				"https://github.com/libffi/libffi/releases/download/v$VER"; do
				curl -sSfL --retry 3 --retry-all-errors "$base/$1" -o "$1" && return 0
			done
			return 1
		}
		fetch "libffi-$VER.tar.gz"
		echo "$SHA512  libffi-$VER.tar.gz" | sha512sum -c -
	]],
		opts
	)
	cmd([[tar -xf "libffi-$VER.tar.gz"]], opts)
end

function build()
	cmd(
		[[
		cd "libffi-$VER"
		./configure \
			--prefix=/usr \
			--disable-static \
			--disable-multi-os-directory \
			--disable-exec-static-tramp \
			--enable-pax_emutramp
		make -j"$(nproc)"
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "libffi-$VER"
		make DESTDIR="$ROOT" install
	]],
		opts
	)

	local src = "libffi-" .. version
	zlicense(src .. "/LICENSE")
	zdoc(src .. "/README.md")
end

function test()
	cmd(
		[[
		test -e "$ROOT/usr/lib/libffi.so.8"
		test -e "$ROOT/usr/lib/libffi.so"
		test -f "$ROOT/usr/include/ffi.h"
		test -f "$ROOT/usr/lib/pkgconfig/libffi.pc"
		nm -D --defined-only "$ROOT/usr/lib/libffi.so.8" | grep -qw ffi_call
	]],
		opts
	)
	return true
end
