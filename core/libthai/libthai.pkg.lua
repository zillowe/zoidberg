local version = ZOI.VERSION or "0.1.30"
-- libthai releases are not signed. The hash matches Gentoo's Manifest and
-- Alpine Linux's APKBUILD.
local sha512 = "c84d575b6855d54b1ea1d9878a94153ba7807cc736f7bf01327d17a6444c6fd4b18deae2ab5a2612847892c9d94ed4ceb54fbf25244aa6eb88a3605260ad328e"

metadata({
	name = "libthai",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Thai language support routines",
	website = "https://linux.thai.net/projects/libthai",
	git = "https://github.com/tlwg/libthai",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Theppitak Karoonboonyanan",
		website = "https://github.com/tlwg",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libthai.so.0" },
		hints = { dnf = "libthai", pacman = "libthai" },
	},
	provides = { "libthai.so" },
	tags = { "c", "library", "i18n", "thai" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/libdatrie",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/libdatrie",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://github.com/tlwg/libthai/releases/download/v$VER/libthai-$VER.tar.xz" \
			-o "libthai-$VER.tar.xz"
		echo "$SHA512  libthai-$VER.tar.xz" | sha512sum -c -
		tar -xf "libthai-$VER.tar.xz"
	]],
		opts
	)
end

function build()
	-- Without the Doxygen API documentation (Arch Linux builds it).
	cmd(
		[[
		cd "libthai-$VER"
		./configure \
			--prefix=/usr \
			--sysconfdir=/etc \
			--localstatedir=/var \
			--disable-static \
			--disable-doxygen-doc
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "libthai-$VER"
		make DESTDIR="$ROOT" install
		rm -f "$ROOT"/usr/lib/*.la
	]],
		opts
	)
	zlicense("libthai-" .. version .. "/COPYING")
end

function test()
	cmd(
		[[
		test -e "$ROOT/usr/lib/libthai.so"
		test -s "$ROOT/usr/share/libthai/thbrk.tri"
	]],
		opts
	)
	return true
end
