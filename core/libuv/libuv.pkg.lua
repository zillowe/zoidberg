local version = ZOI.VERSION or "1.53.0"
local sha512 = "751837a07bc92e7938c3ebd94535461e65eec918e6ef9591481063107fc3b103dc0ea63e1192178b5107765492a0feb8012afcd984d98b2514afb7cdb0e4014e"
-- Release signing key (Santiago Gimeno), one of the maintainer keys Arch
-- Linux lists. Arch builds the signed git tag; this is upstream's signed
-- release tarball from dist.libuv.org, whose hash matches Gentoo's
-- Manifest (sha512).
local signing_key = "612F0EAD9401622379DF4402F28C3C8DA33C03BE"

metadata({
	name = "libuv",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Multi-platform support library with a focus on asynchronous I/O",
	website = "https://libuv.org/",
	git = "https://github.com/libuv/libuv",
	-- The documentation (here the man page) is CC-BY-4.0.
	license = "MIT AND BSD-2-Clause AND ISC AND CC-BY-4.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "libuv project contributors",
		website = "https://github.com/libuv/libuv",
	},
	provides = { "libuv.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libuv.so.1" },
		hints = { dnf = "libuv", pacman = "libuv" },
		-- Where the host lacks it, Zoi (1.31+) installs only its libraries,
		-- privately (lib/zoi-private), for the programs that need them.
		private = true,
	},
	tags = { "c", "library", "async-io", "event-loop" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- autoconf, automake and libtool for autogen.sh
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/make",
					-- Builds the man page.
					"zoi:@core/python/sphinx",
					"zoi:@core/python/sphinx-copybutton",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/libnsl",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	local tarball = "libuv-v" .. version .. ".tar.gz"
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://dist.libuv.org/dist/v$VER/libuv-v$VER.tar.gz" \
			-o "libuv-v$VER.tar.gz"
		curl -sSfL --retry 3 --retry-all-errors \
			"https://dist.libuv.org/dist/v$VER/libuv-v$VER.tar.gz.sign" \
			-o "libuv-v$VER.tar.gz.sign"
		echo "$SHA512  libuv-v$VER.tar.gz" | sha512sum -c -
	]],
		opts
	)
	local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key .. ".asc"
	if not verifySignature(tarball, tarball .. ".sign", key) then
		error("bad upstream signature on " .. tarball)
	end
	cmd([[tar -xf "libuv-v$VER.tar.gz"]], opts)
end

function build()
	-- Options follow Arch Linux's PKGBUILD. (Arch also drops two tests that
	-- fail on its build server; the test suite is not run here.)
	cmd(
		[[
		cd "libuv-v$VER"
		./autogen.sh
		./configure --prefix=/usr
		make -j"$(nproc)"
		make man -C docs
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "libuv-v$VER"
		make DESTDIR="$ROOT" install
		install -Dm644 AUTHORS "$ROOT/usr/share/doc/libuv/AUTHORS"
		install -Dm644 README.md "$ROOT/usr/share/doc/libuv/README.md"
		install -Dm644 ChangeLog "$ROOT/usr/share/doc/libuv/ChangeLog"
		install -Dm644 docs/build/man/libuv.1 "$ROOT/usr/share/man/man1/libuv.1"
	]],
		opts
	)

	local src = "libuv-v" .. version
	zlicense(src .. "/LICENSE")
	zlicense(src .. "/LICENSE-extra")
	zlicense(src .. "/LICENSE-docs")
end

function test()
	cmd(
		[[
		test -e "$ROOT/usr/lib/libuv.so"
		test -e "$ROOT/usr/include/uv.h"
	]],
		opts
	)
	return true
end
