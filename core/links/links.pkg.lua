local version = ZOI.VERSION or "2.30"
local sha512 = "265f71fcd80a160b48b9572c4ca326c26a45032fbca69be3f3b6e60af136152daa22884e097ef719db950607425eb0e8c7f8714047f2476000301fd2b76c3806"
-- Upstream publishes no signatures (and serves plain HTTP); the release is
-- pinned by hash, which Gentoo's Manifest and Alpine's APKBUILD both list.

metadata({
	name = "links",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A text WWW browser, similar to Lynx",
	website = "http://links.twibright.com/",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Mikulas Patocka and the Twibright Labs links developers",
		website = "http://links.twibright.com/",
	},
	bins = { "links" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "links" },
		hints = { dnf = "links", pacman = "links" },
	},
	tags = { "c", "cli", "web-browser", "networking" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/brotli",
					"zoi:@core/bzip2",
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/gpm",
					"zoi:@core/libevent",
					"zoi:@core/make",
					"zoi:@core/openssl",
					"zoi:@core/xz",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/brotli",
			"zoi:@core/bzip2",
			"zoi:@core/glibc",
			"zoi:@core/gpm",
			"zoi:@core/libevent",
			"zoi:@core/openssl",
			"zoi:@core/xz",
			"zoi:@core/zlib",
			"zoi:@core/zstd",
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
			"http://links.twibright.com/download/links-$VER.tar.bz2" \
			-o "links-$VER.tar.bz2"
		echo "$SHA512  links-$VER.tar.bz2" | sha512sum -c -
		tar -xf "links-$VER.tar.bz2"
		cd "links-$VER"
		# Arch Linux's patch: builds with current GCC.
		patch -Np1 -i "$PKGLUADIR/patches/0001-fix-build-with-recent-gcc.patch"
		sed -i '/AC_PROG_CC/a AC_PROG_CXX/' configure.in
		autoreconf -fi
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux's text-mode links. Arch's second build,
	-- xlinks (graphics for X11 and the framebuffer), needs libX11 and image
	-- libraries Zoidberg's core lacks and is not packaged.
	cmd(
		[[
		cd "links-$VER"
		(
			cd intl
			./gen-intl
			./synclang
		)
		./configure \
			--prefix=/usr \
			--mandir=/usr/share/man \
			--disable-javascript \
			--disable-graphics \
			--without-x \
			--without-fb
		make
	]],
		opts
	)
end

function package()
	cmd([[make -C "links-$VER" DESTDIR="$ROOT" install]], opts)

	zlicense("links-" .. version .. "/COPYING")
end

function test()
	cmd([["$ROOT/usr/bin/links" -version]], opts)
	return true
end
