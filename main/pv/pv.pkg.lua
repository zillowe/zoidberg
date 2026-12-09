local version = ZOI.VERSION or "1.12.7"
local sha512 = "5327806d445d3444d17ce97085477d466d76abd851dbf62534ff9c5e35efed6ad6439ce36c9e2a44a2f50723038e942b764f54bed396a2c8452a2b04e21b40fe"
-- Release signing key (Andrew Wood), the first of those Arch Linux lists,
-- from upstream's https://www.ivarch.com/public-key.txt. The hash matches
-- Gentoo's Manifest and Alpine Linux's APKBUILD (sha512).
local signing_key = "D8FF44A79CC8A61EF694FA7EB883E01314DA8E84"

metadata({
	name = "pv",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A terminal-based tool for monitoring the progress of data through a pipeline",
	website = "https://www.ivarch.com/programs/pv.shtml",
	git = "https://codeberg.org/a-j-wood/pv",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Andrew Wood",
		website = "https://www.ivarch.com/",
	},
	bins = { "pv" },
	scope = "system",
	-- Portable: it only needs the host's glibc. In user or project scope it
	-- goes into the store.
	scopes = { "system", "user", "project" },
	platforms = { "linux-amd64" },
	types = { "source" },
	tags = { "c", "cli", "pipeline", "progress" },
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
local opts = { check = true, env = { DEST = stage_root(), VER = version, SHA512 = sha512 } }

function prepare()
	local tarball = "pv-" .. version .. ".tar.gz"
	cmd(
		[[
		fetch() {
			for base in \
				"https://www.ivarch.com/programs/sources"; do
				curl -sSfL --retry 3 --retry-all-errors "$base/$1" -o "$2" && return 0
			done
			return 1
		}
		fetch "pv-$VER.tar.gz" "pv-$VER.tar.gz"
		# Upstream publishes the detached signature as .tar.gz.txt.
		fetch "pv-$VER.tar.gz.txt" "pv-$VER.tar.gz.asc"
		echo "$SHA512  pv-$VER.tar.gz" | sha512sum -c -
	]],
		opts
	)
	local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key .. ".asc"
	if not verifySignature(tarball, tarball .. ".asc", key) then
		error("bad upstream signature on " .. tarball)
	end
	cmd([[tar -xf "pv-$VER.tar.gz"]], opts)
end

function build()
	-- As Arch Linux's PKGBUILD, plus upstream's test suite.
	cmd(
		[[
		cd "pv-$VER"
		./configure --prefix=/usr
		make
		make check
	]],
		opts
	)
end

function package()
	cmd([[make -C "pv-$VER" DESTDIR="$DEST" install]], opts)

	zlicense("pv-" .. version .. "/docs/COPYING")
end

function test()
	cmd(
		[[
		"$ROOT/usr/bin/pv" --version | grep -qF "pv $VER"
		head -c 1048576 /dev/zero | "$ROOT/usr/bin/pv" -q | wc -c | grep -qx 1048576
	]],
		opts
	)
	return true
end
