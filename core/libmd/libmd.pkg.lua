local version = ZOI.VERSION or "1.3.0"
local sha512 = "bc09299855fe21030fd15fcbf3981105b7c2fd1bc84ad9737a54e593236509d2f5cbef97feb7ec59cd520fbb95793f78c627b120b65b48ba4967fce4a1b47d5a"
-- The hash matches Arch Linux's PKGBUILD and Gentoo's Manifest.
-- Release signing key (Guillem Jover, libmd's maintainer); listed as a valid key by Arch Linux.
local signing_keys = {
	"4F3E74F436050C10F5696574B972BF3EA4AE57A3", -- Guillem Jover, libmd's maintainer
}

metadata({
	name = "libmd",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Message Digest functions from BSD systems",
	website = "https://www.hadrons.org/software/libmd/",
	git = "https://git.hadrons.org/cgit/libmd.git",
	license = "BSD-3-Clause AND BSD-2-Clause AND ISC AND Beerware AND CC-PDM-1.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Guillem Jover",
		website = "https://git.hadrons.org/cgit/libmd.git",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libmd.so.0" },
		hints = { dnf = "libmd", pacman = "libmd" },
	},
	provides = { "libmd.so" },
	tags = { "c", "library", "hash" },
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
			"zoi:@core/glibc",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512, TOP = "libmd-" .. version } }

function prepare()
	local tarball = "libmd-" .. version .. ".tar.xz"
	cmd(
		[[
		fetch() {
			for base in \
				"https://libbsd.freedesktop.org/releases" \
				"https://archive.hadrons.org/software/libmd"; do
				curl -sSfL --retry 3 --retry-all-errors "$base/$1" -o "$1" && return 0
			done
			return 1
		}
		fetch "libmd-$VER.tar.xz"
		fetch "libmd-$VER.tar.xz.asc"
		echo "$SHA512  libmd-$VER.tar.xz" | sha512sum -c -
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
		tar -xf "libmd-$VER.tar.xz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "$TOP"
		./configure --prefix=/usr --disable-static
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
		rm -f "$ROOT"/usr/lib/*.la
	]],
		opts
	)
	zlicense("libmd-" .. version .. "/COPYING")
end

function test()
	cmd(
		[[
		test -e "$ROOT/usr/lib/libmd.so"
	]],
		opts
	)
	return true
end
