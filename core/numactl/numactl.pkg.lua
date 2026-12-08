local version = ZOI.VERSION or "2.0.19"
local sha512 = "484b7001e7b4efa32784353e937857e83cf62abbfab92a51cc8573cb49104a1084ffcefd8c5fb66cd389d08eaf201568bbca800cab7a48c42fcdf4397d4d10dc"
-- Upstream does not sign its releases. This is the release tarball from
-- GitHub, pinned by hash; the hash matches Gentoo's Manifest.

metadata({
	name = "numactl",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Simple NUMA policy support",
	website = "https://github.com/numactl/numactl",
	git = "https://github.com/numactl/numactl",
	license = "GPL-2.0-only AND LGPL-2.1-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Andi Kleen and the numactl contributors",
		website = "https://github.com/numactl/numactl",
	},
	bins = {
		"memhog",
		"migratepages",
		"migspeed",
		"numactl",
		"numademo",
		"numastat",
	},
	provides = { "libnuma.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libnuma.so.1" },
		hints = { dnf = "numactl-libs", pacman = "numactl" },
	},
	tags = { "c", "library", "cli", "numa" },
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
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	-- Arch Linux builds GitHub's archive of the tag and runs autoreconf; the
	-- release tarball already ships the generated configure script.
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://github.com/numactl/numactl/releases/download/v$VER/numactl-$VER.tar.gz" \
			-o "numactl-$VER.tar.gz"
		echo "$SHA512  numactl-$VER.tar.gz" | sha512sum -c -
		tar -xf "numactl-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "numactl-$VER"
		./configure --prefix=/usr
		# As Arch Linux: prevent excessive overlinking due to libtool.
		sed -i -e 's/ -shared / -Wl,-O1,--as-needed\0/g' libtool
		make -j"$(nproc)"
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "numactl-$VER"
		make DESTDIR="$ROOT" install
		install -vDm644 README.md -t "$ROOT/usr/share/doc/numactl/"
		# As Arch Linux: move_pages(2) comes from man-pages, more up to date.
		rm -rf "$ROOT/usr/share/man/man2"
	]],
		opts
	)

	zlicense("numactl-" .. version .. "/LICENSE.GPL2")
	zlicense("numactl-" .. version .. "/LICENSE.LGPL2.1")
end

function test()
	cmd(
		[[
		# The tools link the libnuma staged here, not the system's.
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		"$ROOT/usr/bin/numactl" --version
		"$ROOT/usr/bin/numastat" -V
		test -e "$ROOT/usr/lib/libnuma.so.1"
	]],
		opts
	)
	return true
end
