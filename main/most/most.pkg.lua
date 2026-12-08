local version = ZOI.VERSION or "5.2.0"
local sha512 = "3aa3cb46ddd456532a009fb9cfcd746971396be33e03e52a15b754a6d7683f4efd020edb0ec4eb36d22ba20f050aaac4ba6cdd3b69bb5701ea58ddb9a903c59d"
-- Release signing key (John E. Davis), as listed by Arch Linux. The hash
-- matches Arch's PKGBUILD and Gentoo's Manifest (sha512).
local signing_key = "64083373E9E1DE997EBBE7784B82D0B82930237D"

metadata({
	name = "most",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "A terminal pager similar to 'more' and 'less'",
	website = "https://www.jedsoft.org/most/index.html",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "John E. Davis",
		website = "https://www.jedsoft.org/most/",
	},
	bins = { "most" },
	scope = "system",
	-- Portable: the host provides glibc (its compat table); slang is
	-- installed privately where it is missing. In user or project scope it
	-- goes into the package store.
	scopes = { "system", "user", "project" },
	platforms = { "linux-amd64" },
	types = { "source" },
	tags = { "c", "cli", "pager" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/slang",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/slang",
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

-- Where most finds libraries Zoi installed privately, relative to it (Zoi
-- before 1.31 does not define ZOI.PRIVATE_RPATH).
local private_rpath = ZOI.PRIVATE_RPATH or "$ORIGIN/../lib/zoi-private"

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = {
	check = true,
	env = {
		DEST = stage_root(),
		VER = version,
		SHA512 = sha512,
		-- GNU ld writes LD_RUN_PATH into programs linked without an -rpath
		-- of their own, so most finds privately installed libraries.
		LD_RUN_PATH = private_rpath,
	},
}

function prepare()
	local tarball = "most-" .. version .. ".tar.gz"
	cmd(
		[[
		base="https://www.jedsoft.org/releases/most"
		curl -sSfL --retry 3 --retry-all-errors "$base/most-$VER.tar.gz" -o "most-$VER.tar.gz"
		curl -sSfL --retry 3 --retry-all-errors "$base/most-$VER.tar.gz.asc" -o "most-$VER.tar.gz.asc"
		echo "$SHA512  most-$VER.tar.gz" | sha512sum -c -
	]],
		opts
	)
	local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key .. ".asc"
	if not verifySignature(tarball, tarball .. ".asc", key) then
		error("bad upstream signature on " .. tarball)
	end
	-- Arch Linux's patches: install without stripping (so debug symbols
	-- can be split off), and fix a buffer overflow in most_message
	-- (https://gitlab.archlinux.org/archlinux/packaging/packages/most/-/issues/1).
	cmd(
		[[
		tar -xf "most-$VER.tar.gz"
		patch -d "most-$VER" -Np1 -i "$PKGLUADIR/patches/most-5.2.0-no-strip.patch"
		patch -d "most-$VER" -Np1 -i "$PKGLUADIR/patches/most-5.2.0-most_message-buffer-overlow.patch"
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux's PKGBUILD.
	cmd(
		[[
		cd "most-$VER"
		./configure --prefix=/usr --sysconfdir=/etc
		make
	]],
		opts
	)
end

function package()
	-- Installs into a staging directory: the program goes to $DEST, the
	-- man page where each scope's man looks.
	cmd(
		[[
		rm -rf _inst
		make -C "most-$VER" DESTDIR="$PWD/_inst" install
		install -Dm755 _inst/usr/bin/most "$DEST/usr/bin/most"
	]],
		opts
	)

	zman("_inst/usr/share/man/man1/most.1")
	zlicense("most-" .. version .. "/COPYING")
end

function test()
	-- most prints its version to stderr and exits with status 1.
	cmd(
		[[
		if "$ROOT/usr/bin/most" --version 2>most-version.txt; then :; fi
		grep -q "MOST version $VER" most-version.txt
		rm most-version.txt
	]],
		opts
	)
	return true
end
