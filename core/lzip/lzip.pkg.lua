local version = ZOI.VERSION or "1.26"
-- The hash matches Gentoo's Manifest and Alpine Linux's APKBUILD.
local sha512 = "df99d7c9ce932486aec64fe9f9c378a9f98300deac6f6065c9543006cf35daeb52b419316d4672c182acbd0c8105388267947dfc9267965697d521259d59a0ad"
-- 1E5AEE0B18C0DEB45D64AA0325B62C9821501AA0: Antonio Diaz Diaz, lzip's author; listed as a valid key by Arch Linux.
local signing_keys = { "1E5AEE0B18C0DEB45D64AA0325B62C9821501AA0" }

metadata({
	name = "lzip",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A lossless data compressor based on the LZMA algorithm",
	website = "https://www.nongnu.org/lzip/lzip.html",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Antonio Diaz Diaz",
		website = "https://www.nongnu.org/lzip/lzip.html",
	},
	bins = { "lzip" },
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
	local tarball = "lzip-" .. version .. ".tar.gz"
	cmd(
		[[
		fetch() {
			for base in \
				"https://download.savannah.gnu.org/releases/lzip"; do
				curl -sSfL --retry 3 --retry-all-errors "$base/$1" -o "${2:-$1}" && return 0
			done
			return 1
		}
		fetch "lzip-$VER.tar.gz" "lzip-$VER.tar.gz"
		fetch "lzip-$VER.tar.gz.sig" "lzip-$VER.tar.gz.sig"
		echo "$SHA512  lzip-$VER.tar.gz" | sha512sum -c -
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
	cmd([[tar -xf "lzip-$VER.tar.gz"]], opts)
end

function build()
	cmd(
		[[
		cd "lzip-$VER"
		./configure --prefix=/usr
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "lzip-$VER"
		make DESTDIR="$ROOT" install install-man
	]],
		opts
	)
	zlicense("lzip-" .. version .. "/COPYING")
end

function test()
	cmd(
		[[
		"$ROOT/usr/bin/lzip" --version | grep -F "$VER"
	]],
		opts
	)
	return true
end
