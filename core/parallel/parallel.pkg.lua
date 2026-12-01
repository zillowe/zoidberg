local version = ZOI.VERSION or "20261122"
local sha512 = "08c81ee820afd071b0f21f3d54d6a70b82fec87c9dcff6b99d24557f6f27cdef96a3d585c109e2a77121521057959dd90697b633198ffb82499184b5cfbb49c9"
-- The hash matches Arch Linux's PKGBUILD.
-- Release signing key (Ole Tange, GNU parallel's author); listed as a valid key by Arch Linux.
local signing_keys = {
	"CDA01A4208C4F74506107E7BD1AB451688888888", -- Ole Tange, GNU parallel's author
}

metadata({
	name = "parallel",
	repo = "core",
	version = version,
	revision = "1",
	description = "A shell tool for executing jobs in parallel",
	website = "https://www.gnu.org/software/parallel/",
	license = "GPL-3.0-or-later AND GFDL-1.3-or-later AND CC-BY-SA-4.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Ole Tange",
		website = "https://www.gnu.org/software/parallel/",
	},
	bins = { "env_parallel", "niceload", "parallel", "parcat", "parset", "parsort", "sem", "sql" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"pacman:curl",
					"pacman:make",
					"pacman:patch",
					"pacman:perl",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/perl",
			"zoi:@core/procps-ng",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512, TOP = "parallel-" .. version } }

function prepare()
	local tarball = "parallel-" .. version .. ".tar.bz2"
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors "https://ftpmirror.gnu.org/gnu/parallel/parallel-$VER.tar.bz2" -o "parallel-$VER.tar.bz2"
		curl -sSfL --retry 3 --retry-all-errors "https://ftpmirror.gnu.org/gnu/parallel/parallel-$VER.tar.bz2.sig" -o "parallel-$VER.tar.bz2.sig"
		echo "$SHA512  parallel-$VER.tar.bz2" | sha512sum -c -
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
	cmd(
		[[
		tar -xf "parallel-$VER.tar.bz2"
		# Arch Linux's patches, from patches/.
		patch -d "$TOP" -Np1 -i "$PKGLUADIR/patches/0001-remove-citation-things.patch"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "$TOP"
		./configure --prefix=/usr
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "$TOP"
		make DESTDIR="$ROOT" install
	]],
		opts
	)
	zlicense("parallel-" .. version .. "/LICENSES/GPL-3.0-or-later.txt")
	zlicense("parallel-" .. version .. "/LICENSES/GFDL-1.3-or-later.txt")
	zlicense("parallel-" .. version .. "/LICENSES/CC-BY-SA-4.0.txt")
end

function test()
	cmd(
		[[
		"$ROOT/usr/bin/parallel" --version | grep -F "$VER"
	]],
		opts
	)
	return true
end
