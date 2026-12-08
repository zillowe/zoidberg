local version = ZOI.VERSION or "3.3"
-- The hash matches Gentoo's Manifest and Alpine Linux's APKBUILD.
local sha512 = "246b75b8ce7d77d6a8725cd15f1cf2e68da404812573af1d5bf32dbe6ad4228f48757baefc77bcb1f5597c2397043c04d31d8a04ab507bfa7a80f85e1ab6045f"
-- EDEB87A500CC0A211677FBFD93C08C88471097CD: Marcel Schaible, gperf's maintainer; listed as a valid key by Arch Linux.
-- E0FFBD975397F77A32AB76ECB6301D9E1BBEAC08: Bruno Haible; listed as a valid key by Arch Linux.
local signing_keys = { "EDEB87A500CC0A211677FBFD93C08C88471097CD", "E0FFBD975397F77A32AB76ECB6301D9E1BBEAC08" }

metadata({
	name = "gperf",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Perfect hash function generator",
	website = "https://www.gnu.org/software/gperf/",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Free Software Foundation",
		website = "https://www.gnu.org/software/gperf/",
	},
	bins = { "gperf" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "gperf" },
		hints = { dnf = "gperf", pacman = "gperf" },
	},
	tags = { "cpp", "build-tool", "hash" },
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
	local tarball = "gperf-" .. version .. ".tar.gz"
	cmd(
		[[
		fetch() {
			for base in \
				"https://ftpmirror.gnu.org/gnu/gperf" \
				"https://ftp.gnu.org/gnu/gperf"; do
				curl -sSfL --retry 3 --retry-all-errors "$base/$1" -o "${2:-$1}" && return 0
			done
			return 1
		}
		fetch "gperf-$VER.tar.gz" "gperf-$VER.tar.gz"
		fetch "gperf-$VER.tar.gz.sig" "gperf-$VER.tar.gz.sig"
		echo "$SHA512  gperf-$VER.tar.gz" | sha512sum -c -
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
	cmd([[tar -xf "gperf-$VER.tar.gz"]], opts)
end

function build()
	cmd(
		[[
		cd "gperf-$VER"
		./configure --prefix=/usr --docdir=/usr/share/gperf/doc
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "gperf-$VER"
		make DESTDIR="$ROOT" install
	]],
		opts
	)
	zlicense("gperf-" .. version .. "/COPYING")
end

function test()
	cmd(
		[[
		"$ROOT/usr/bin/gperf" --version | grep -F "$VER"
	]],
		opts
	)
	return true
end
