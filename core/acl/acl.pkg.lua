local version = ZOI.VERSION or "2.4.0"
local sha512 =
	"d81737abe566310a1a9de207cbf204449bd55ce5b549c6613e5f474a6592e03fac7c80826ddce7543a954d32b99d8b5e25c5e3dcc5fab7b1b381627cc1240de6"
-- Release signing key (Andreas Gruenbacher), from upstream's keyring.
local signing_key = "259B3792B3D6D319212CC4DCD5BF9FEB0313653A"

metadata({
	name = "acl",
	repo = "core",
	version = version,
	revision = "5",
	debug = { sub_package = true },
	description = "Access control list utilities, libraries and headers",
	website = "https://savannah.nongnu.org/projects/acl",
	license = "LGPL-2.1-or-later AND GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The acl developers",
		website = "https://savannah.nongnu.org/projects/acl",
	},
	bins = { "chacl", "getfacl", "setfacl" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libacl.so.1" },
		hints = { dnf = "libacl", pacman = "acl" },
	},
	tags = { "c", "library", "cli", "filesystem", "acl" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/attr",
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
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

local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	local tarball = "acl-" .. version .. ".tar.xz"
	cmd(
		[[
		fetch() {
			for base in \
				"https://download.savannah.nongnu.org/releases/acl" \
				"https://download-mirror.savannah.gnu.org/releases/acl"; do
				curl -sSfL --retry 3 --retry-all-errors "$base/$1" -o "$1" && return 0
			done
			return 1
		}
		fetch "acl-$VER.tar.xz"
		fetch "acl-$VER.tar.xz.sig"
		echo "$SHA512  acl-$VER.tar.xz" | sha512sum -c -
	]],
		opts
	)
	local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key .. ".asc"
	if not verifySignature(tarball, tarball .. ".sig", key) then
		error("bad upstream signature on " .. tarball)
	end
	cmd([[tar -xf "acl-$VER.tar.xz"]], opts)
end

function build()
	cmd(
		[[
		cd "acl-$VER"
		./configure \
			--libdir=/usr/lib \
			--libexecdir=/usr/lib \
			--prefix=/usr
		sed -i -e 's/ -shared / -Wl,-O1,--as-needed\0/g' libtool
		make -j"$(nproc)"
	]],
		opts
	)
end

function package()
	cmd(
		[[
		make -C "acl-$VER" DESTDIR="$ROOT" install
	]],
		opts
	)

	zlicense("acl-" .. version .. "/doc/COPYING")
	zlicense("acl-" .. version .. "/doc/COPYING.LGPL")
end

function test()
	cmd(
		[[
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/getfacl" --version
	]],
		{ check = true }
	)
	return true
end
