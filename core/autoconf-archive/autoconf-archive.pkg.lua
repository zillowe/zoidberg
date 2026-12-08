local version = ZOI.VERSION or "2026.11.11"
-- The hash matches Alpine Linux's APKBUILD.
local sha512 = "1d2f340c3485594da9b1feb25862a8e738eaacc6698c52514c92bd4c968554eaa6d79591dd776c4794c3580f1b3c8ef6d190b246dbd0875b96be15a564c9958f"
-- 1A4F63A13A4649B632F65EE141BC28FE99089D72: Peter Simons, the Autoconf Archive's maintainer; listed as a valid key by Arch Linux.
local signing_keys = { "1A4F63A13A4649B632F65EE141BC28FE99089D72" }

metadata({
	name = "autoconf-archive",
	repo = "core",
	version = version,
	revision = "1",
	description = "A collection of freely re-usable Autoconf macros",
	website = "https://www.gnu.org/software/autoconf-archive/",
	license = "GPL-3.0-or-later WITH Autoconf-exception-3.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Autoconf Archive authors",
		website = "https://www.gnu.org/software/autoconf-archive/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "build-tool", "autoconf" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/make",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/autoconf",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	local tarball = "autoconf-archive-" .. version .. ".tar.xz"
	cmd(
		[[
		fetch() {
			for base in \
				"https://ftpmirror.gnu.org/gnu/autoconf-archive" \
				"https://ftp.gnu.org/gnu/autoconf-archive"; do
				curl -sSfL --retry 3 --retry-all-errors "$base/$1" -o "${2:-$1}" && return 0
			done
			return 1
		}
		fetch "autoconf-archive-$VER.tar.xz" "autoconf-archive-$VER.tar.xz"
		fetch "autoconf-archive-$VER.tar.xz.sig" "autoconf-archive-$VER.tar.xz.sig"
		echo "$SHA512  autoconf-archive-$VER.tar.xz" | sha512sum -c -
	]],
		opts
	)
	local verified = false
	for _, fpr in ipairs(signing_keys) do
		local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. fpr .. ".asc"
		if verifySignature(tarball, tarball .. ".sig", key) then
			verified = true
			break
		end
	end
	if not verified then
		error("bad upstream signature on " .. tarball)
	end
	cmd([[tar -xf "autoconf-archive-$VER.tar.xz"]], opts)
end

function build()
	cmd(
		[[
		cd "autoconf-archive-$VER"
		./configure --prefix=/usr
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "autoconf-archive-$VER"
		make DESTDIR="$ROOT" install
	]],
		opts
	)
	zlicense("autoconf-archive-" .. version .. "/COPYING")
	zlicense("autoconf-archive-" .. version .. "/COPYING.EXCEPTION")
end

function test()
	cmd(
		[[
		test -f "$ROOT/usr/share/aclocal/ax_cxx_compile_stdcxx.m4"
	]],
		opts
	)
	return true
end
