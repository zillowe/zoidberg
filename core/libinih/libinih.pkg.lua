local version = ZOI.VERSION or "63"
local sha512 =
	"0aede2f2dbb70e6ee855743045d423a0f399c6361f84813be5b912ca84b4dfe40013857b91390d9b156f8bc53067582ea66e6c7de339f4b0fb7436b10143a059"
-- Upstream publishes no signature; this is GitHub's archive of the r63 tag,
-- pinned by hash. Arch Linux, Gentoo and Alpine Linux were still on r62
-- when it was recorded, so the hash is from the downloaded archive.

metadata({
	name = "libinih",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A simple .INI file parser written in C",
	website = "https://github.com/benhoyt/inih",
	git = "https://github.com/benhoyt/inih",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Ben Hoyt",
		website = "https://github.com/benhoyt",
	},
	provides = { "libinih.so", "libINIReader.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libINIReader.so.0", "libinih.so.0" },
		hints = { dnf = "inih-cpp inih", pacman = "libinih" },
	},
	tags = { "c", "library", "ini", "parser" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/meson",
					"zoi:@core/ninja",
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
	-- The archive unpacks to inih-r<version>.
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://github.com/benhoyt/inih/archive/r$VER.tar.gz" \
			-o "inih-$VER.tar.gz"
		echo "$SHA512  inih-$VER.tar.gz" | sha512sum -c -
		tar -xf "inih-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux's PKGBUILD: shared libraries, installed
	-- with their pkg-config files, and the C++ INIReader.
	cmd(
		[[
		meson setup "inih-r$VER" build \
			--prefix=/usr \
			--buildtype=release \
			-Ddefault_library=shared \
			-Ddistro_install=true \
			-Dwith_INIReader=true
		meson compile -C build -j"$(nproc)"
	]],
		opts
	)
end

function package()
	cmd([[DESTDIR="$ROOT" meson install -C build]], opts)

	local src = "inih-r" .. version
	zdoc(src .. "/README.md")
	zlicense(src .. "/LICENSE.txt")
end

function test()
	cmd(
		[[
		test -f "$ROOT/usr/include/ini.h"
		test -e "$ROOT/usr/lib/libinih.so.0"
		test -e "$ROOT/usr/lib/libINIReader.so.0"
	]],
		opts
	)
	return true
end
