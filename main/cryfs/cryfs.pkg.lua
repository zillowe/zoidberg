local version = ZOI.VERSION or "1.0.3"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (GitHub release asset); the hash matches
-- Gentoo's Manifest (SHA512). Arch Linux builds the same release from the
-- git tag. Upstream signs it with the CryFS Team key Arch Linux lists, but
-- that key expired in April 2026, so the hash stands in for it.
local sha512 =
	"40bf01e0f60de1b71b1caf0b0a2c7fd9b4a13748aad0f6a3a38156385451aa1e7d27d050565d145f1d498f85742edce765121dad6ef39994f81d7c666d7c50bb"

-- CryFS, an encrypted FUSE file system for cloud storage, as Arch Linux
-- builds it: against the system Boost, fmt, spdlog and range-v3
-- (@main/range-v3), with the crypto++ copy upstream vendors (as Arch Linux),
-- FUSE 2, without the online update checks (CRYFS_UPDATE_CHECKS=OFF), the
-- tests not built (as Arch Linux), and the manual pages installed with the
-- distribution's build type (Arch Linux's doc/CMakeLists.txt edit).
-- Plasma Vault (@main/kde/plasma-vault) opens CryFS vaults with it.

metadata({
	name = "cryfs",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Cryptographic filesystem for the cloud",
	website = "https://www.cryfs.org",
	git = "https://github.com/cryfs/cryfs",
	license = "LGPL-3.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Sebastian Messmer and the CryFS contributors",
		website = "https://www.cryfs.org",
	},
	bins = { "cryfs", "cryfs-unmount" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	ci = {
		-- Heavily templated C++ (Boost, crypto++, range-v3): the largest runner.
		tags = {
			["linux-amd64"] = "saas-linux-2xlarge-amd64",
			linux = "saas-linux-2xlarge-amd64",
		},
		timeout = "5h",
	},
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "cryfs" },
		hints = { dnf = "cryfs", pacman = "cryfs", apt = "cryfs" },
	},
	tags = { "c++", "filesystem", "fuse", "encryption", "cloud" },
	sources = {
		{
			url = "https://github.com/cryfs/cryfs/releases/download/" .. version .. "/cryfs-" .. version .. ".tar.xz",
			sha512 = sha512,
			-- The tarball has no top directory.
			extract = "cryfs-" .. version,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cmake",
					"zoi:@core/curl",
					"zoi:@core/fmt",
					"zoi:@core/fuse2",
					"zoi:@core/gcc",
					"zoi:@core/gzip",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/spdlog",
					"zoi:@main/boost:dev",
					"zoi:@main/range-v3",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/fmt",
			"zoi:@core/fuse2",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libgomp",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/spdlog",
			"zoi:@main/boost",
		},
	},
})

local src = "cryfs-" .. version

function build()
	once.run("built", function()
		-- As Arch Linux: the manual pages install with any build type.
		sh.run([[sed -e '/Release/d' -i "$SRC/doc/CMakeLists.txt"]], { SRC = src })
		cmake.configure(src, "build", {
			"-DBUILD_TESTING=OFF",
			"-DCRYFS_UPDATE_CHECKS=OFF",
		})
		cmake.build("build")
	end)
end

function package()
	cmake.install("build")
	sh.run([[install -Dm644 "$SRC/README.md" -t "$ROOT/usr/share/doc/cryfs"]], { SRC = src })
	zlicense(src .. "/LICENSE.txt")
end

function test()
	-- The staged program runs (mounting needs FUSE, which the build has
	-- not), and links the system libraries.
	sh.run(
		[[
		"$ROOT/usr/bin/cryfs" --version 2>&1 | grep -F "$VER"
		readelf -d "$ROOT/usr/bin/cryfs" | grep -q 'libfuse\.so\.2'
		readelf -d "$ROOT/usr/bin/cryfs" | grep -q 'libboost_filesystem'
		test -x "$ROOT/usr/bin/cryfs-unmount"
		ls "$ROOT"/usr/share/man/man1/cryfs.1* >/dev/null
	]],
		{ VER = version }
	)
	return true
end
