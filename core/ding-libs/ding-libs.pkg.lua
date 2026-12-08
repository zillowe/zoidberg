local version = ZOI.VERSION or "0.7.0"
local sha512 = "1eae405b475c5863bffa759b7a1ed999f488eb8ca960608010b4d6b0bd15d6290d8f56fbf4e558db9eb571635088474f65a347fb9c67979a20a250b21a516624"
-- The hash matches Fedora's sources (sha512) for the same release asset.
-- Release signing key (Alexey Tikhonov), the one Arch Linux lists.
local signing_key = "930201AAB42DD1947210B7838D7326351A726211"

metadata({
	name = "ding-libs",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = '"DING is not GNU" helper libraries for SSSD and FreeIPA',
	website = "https://github.com/SSSD/ding-libs",
	git = "https://github.com/SSSD/ding-libs",
	-- The libraries are LGPL-3.0-or-later; the build system and tests are
	-- GPL-3.0-or-later.
	license = "GPL-3.0-or-later AND LGPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The SSSD project",
		website = "https://github.com/SSSD/ding-libs",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libdhash.so.1", "libini_config.so.8" },
		hints = { dnf = "libdhash libini_config", pacman = "ding-libs" },
	},
	tags = { "c", "library", "config" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/check",
					"zoi:@core/curl",
					"zoi:@core/doxygen",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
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
	local tarball = "ding-libs-" .. version .. ".tar.gz"
	cmd(
		[[
		base="https://github.com/SSSD/ding-libs/releases/download/$VER"
		curl -sSfL --retry 3 --retry-all-errors "$base/ding-libs-$VER.tar.gz" -o "ding-libs-$VER.tar.gz"
		curl -sSfL --retry 3 --retry-all-errors "$base/ding-libs-$VER.tar.gz.asc" -o "ding-libs-$VER.tar.gz.asc"
		echo "$SHA512  ding-libs-$VER.tar.gz" | sha512sum -c -
	]],
		opts
	)
	local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key .. ".asc"
	if not verifySignature(tarball, tarball .. ".asc", key) then
		error("bad upstream signature on " .. tarball)
	end
	cmd([[tar -xf "ding-libs-$VER.tar.gz"]], opts)
end

function build()
	-- Options follow Arch Linux's PKGBUILD.
	cmd(
		[[
		cd "ding-libs-$VER"
		./configure --prefix=/usr --disable-static
		make all docs
		make check
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "ding-libs-$VER"
		make DESTDIR="$ROOT" install
	]],
		opts
	)

	local src = "ding-libs-" .. version
	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.LESSER")
end

function test()
	cmd(
		[[
		test -L "$ROOT/usr/lib/libdhash.so"
		test -L "$ROOT/usr/lib/libini_config.so"
		test -f "$ROOT/usr/include/dhash.h"
		test -f "$ROOT/usr/lib/pkgconfig/ini_config.pc"
	]],
		opts
	)
	return true
end
