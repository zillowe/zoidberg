local version = ZOI.VERSION or "1.8.2"
local sha512 = "d4058940cff1cd9946d7f2a9057316bf05915679385386685d140b7a82d870d43ae5b5b4d0a5560c864cf0ef2cc59d7b6ed3afb46b3aea0f4d35329678b2c328"
-- Release signing key (jq Release Signing Key). Arch Linux builds the git
-- tag and lists no key; the fingerprint is the one jq publishes in its
-- repository (sig/jq-release-new.key), and the key file is that copy, as
-- keys.openpgp.org serves it without its user ID (so without a binding
-- signature). The hash matches upstream's sha256sum.txt for the release.
local signing_key = "93079A9511EFC0B7D6CDBFB5B0DA60FB454BAF18"

metadata({
	name = "jq",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Command-line JSON processor",
	website = "https://jqlang.github.io/jq/",
	git = "https://github.com/jqlang/jq",
	-- jq is MIT; the bundled decNumber is under the ICU license and the
	-- manual under CC-BY-3.0 (Arch Linux lists only MIT).
	license = "MIT AND ICU AND CC-BY-3.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Stephen Dolan and the jq contributors",
		website = "https://github.com/jqlang/jq",
	},
	bins = { "jq" },
	provides = { "libjq.so" },
	scope = "system",
	-- Portable: the host provides glibc and the like (their compat tables),
	-- and in user or project scope it goes into the package store.
	scopes = { "system", "user", "project" },
	platforms = { "linux-amd64" },
	types = { "source" },
	tags = { "c", "cli", "json" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/oniguruma",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/oniguruma",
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
	local tarball = "jq-" .. version .. ".tar.gz"
	-- The signature is not a release asset; jq commits it to its
	-- repository under sig/v<version>/.
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://github.com/jqlang/jq/releases/download/jq-$VER/jq-$VER.tar.gz" \
			-o "jq-$VER.tar.gz"
		curl -sSfL --retry 3 --retry-all-errors \
			"https://raw.githubusercontent.com/jqlang/jq/master/sig/v$VER/jq-$VER.tar.gz.asc" \
			-o "jq-$VER.tar.gz.asc"
		echo "$SHA512  jq-$VER.tar.gz" | sha512sum -c -
	]],
		opts
	)
	local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key .. ".asc"
	if not verifySignature(tarball, tarball .. ".asc", key) then
		error("bad upstream signature on " .. tarball)
	end
	cmd([[tar -xf "jq-$VER.tar.gz"]], opts)
end

function build()
	-- Options follow Arch Linux's PKGBUILD (which builds the git tag and so
	-- runs autoreconf first; the release tarball ships its configure). The
	-- system oniguruma is used, not the copy bundled in vendor/.
	cmd(
		[[
		cd "jq-$VER"
		./configure --prefix=/usr --with-oniguruma=yes
		make
		# Some tests run jq without an input file, reading stdin; Zoi before
		# 1.29.26 feeds cmd() scripts through the shell's stdin, so they
		# swallowed the rest of it and the build hung.
		make check </dev/null
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "jq-$VER"
		make DESTDIR="$DEST" prefix=/usr install
		# Libtool archives are not shipped (as with Arch's !libtool).
		rm -f "$DEST"/usr/lib/libjq.la
	]],
		opts
	)

	zlicense("jq-" .. version .. "/COPYING")
end

function test()
	cmd(
		[[
		echo '{"a":[1,2,3]}' |
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/jq" -c '.a | add' |
			grep -qx 6
	]],
		opts
	)
	return true
end
