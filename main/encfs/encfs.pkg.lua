local version = ZOI.VERSION or "1.9.5"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (GitHub release asset); the hash is the one
-- Arch Linux's PKGBUILD and Void Linux's template list (SHA256), and the
-- tarball is checked against its signature with the key Arch Linux lists
-- (Jakob Unterwurzacher's, the key @main/gocryptfs uses).
local sha256 = "4709f05395ccbad6c0a5b40a4619d60aafe3473b1a79bafb3aa700b1f756fd63"
local signing_keys = { "FFF3E01444FED7C316A3545A895F5BC123A02740" }

-- EncFS, an encrypted FUSE file system, as Arch Linux builds it: against
-- the system TinyXML-2 (@main/tinyxml2), OpenSSL and FUSE 2, with libencfs
-- installed as a shared library, translations (gettext) and the manual
-- pages (pod2man). Plasma Vault (@main/kde/plasma-vault) opens EncFS
-- vaults with it. Upstream's unit tests are not part of the default build
-- (Arch Linux does not run them); test() checks the staged programs.

metadata({
	name = "encfs",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Encrypted filesystem in user-space",
	website = "https://vgough.github.io/encfs/",
	git = "https://github.com/vgough/encfs",
	license = "GPL-3.0-or-later AND LGPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Valient Gough and the EncFS contributors",
		website = "https://vgough.github.io/encfs/",
	},
	bins = { "encfs", "encfsctl", "encfssh" },
	provides = { "libencfs.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "encfs" },
		hints = { pacman = "encfs", apt = "encfs" },
	},
	tags = { "c++", "filesystem", "fuse", "encryption" },
	sources = {
		{
			url = "https://github.com/vgough/encfs/releases/download/v"
				.. version
				.. "/encfs-"
				.. version
				.. ".tar.gz",
			sha256 = sha256,
			sig = ".asc",
			keys = signing_keys,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cmake",
					"zoi:@core/fuse2",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/ninja",
					"zoi:@core/openssl",
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
					"zoi:@main/tinyxml2:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/fuse2",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/openssl",
			"zoi:@main/tinyxml2",
		},
	},
})

local src = "encfs-" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DUSE_INTERNAL_TINYXML=OFF",
			"-DINSTALL_LIBENCFS=ON",
			"-DBUILD_SHARED_LIBS=ON",
			-- Only login shells have it on PATH; without it the manual
			-- pages are left out.
			"-DPOD2MAN=/usr/bin/core_perl/pod2man",
			-- As Arch Linux: upstream's CMake files predate CMake 4.
			"-DCMAKE_POLICY_VERSION_MINIMUM=3.5",
		})
		cmake.build("build")
	end)
end

function package()
	cmake.install("build")
	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.GPL")
	zlicense(src .. "/COPYING.LGPL")
end

function test()
	-- The staged programs run against the staged library (mounting needs
	-- FUSE, which the build has not), linked with the system TinyXML-2.
	sh.run(
		[[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		"$ROOT/usr/bin/encfs" --version 2>&1 | grep -F "$VER"
		readelf -d "$ROOT/usr/bin/encfs" | grep -q 'libencfs\.so'
		readelf -d "$(ls "$ROOT"/usr/lib/libencfs.so.* | head -1)" | grep -q 'libtinyxml2\.so'
		test -x "$ROOT/usr/bin/encfsctl"
		test -x "$ROOT/usr/bin/encfssh"
		ls "$ROOT"/usr/share/man/man1/encfs.1* >/dev/null
	]],
		{ VER = version }
	)
	return true
end
