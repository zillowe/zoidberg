local version = ZOI.VERSION or "20260912"
local sha512 = "d85d3622478b9ff3fa68740e3e36895003b922a25a123e35993e52ad8ebf5a07ea018b786016f5f6a1a5cd0eb4a956f829b99f02485eade2cfc2918e7206791f"
-- The hash matches Gentoo's Manifest and Alpine Linux's APKBUILD.
-- Release signing key (Simon J. Gerraty, bmake's maintainer); listed as a valid key by Arch Linux.
local signing_keys = {
	"7E228507C26D8DC164F531BFBA54C8AF755A2A99", -- Simon J. Gerraty, bmake's maintainer
}

metadata({
	name = "bmake",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Portable version of the NetBSD make build tool",
	website = "https://www.crufty.net/help/sjg/bmake.html",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Simon J. Gerraty",
		website = "https://www.crufty.net/help/sjg/bmake.html",
	},
	bins = { "bmake" },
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
					"pacman:gcc",
					"pacman:make",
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
local opts = { check = true, env = { VER = version, SHA512 = sha512, TOP = "bmake" } }

function prepare()
	local tarball = "bmake-" .. version .. ".tar.gz"
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors "https://www.crufty.net/ftp/pub/sjg/bmake-$VER.tar.gz" -o "bmake-$VER.tar.gz"
		curl -sSfL --retry 3 --retry-all-errors "https://www.crufty.net/ftp/pub/sjg/bmake-$VER.tar.gz.asc" -o "bmake-$VER.tar.gz.asc"
		echo "$SHA512  bmake-$VER.tar.gz" | sha512sum -c -
	]],
		opts
	)
	local verified = false
	for _, fpr in ipairs(signing_keys) do
		local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. fpr .. ".asc"
		if verifySignature(tarball, tarball .. ".asc", key) then
			verified = true
			break
		end
	end
	if not verified then
		error("bad upstream signature on " .. tarball)
	end
	cmd(
		[[
		tar -xf "bmake-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "$TOP"
		./boot-strap --prefix=/usr op=build
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "$TOP"
		./boot-strap --install-destdir="$ROOT" --prefix=/usr op=install
	]],
		opts
	)
	zlicense("bmake/LICENSE")
end

function test()
	cmd(
		[[
		test -x "$ROOT/usr/bin/bmake"
	]],
		opts
	)
	return true
end
