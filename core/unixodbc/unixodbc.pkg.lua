local version = ZOI.VERSION or "2.3.14"
local sha512 = "922caa7ed2ad97a194a2b66c9fb69bdebe62d1b74a729d726c79835b9fc13be60c7650c86031062a25b07021ff2c7a936ef9c366d4a148d290932bab453c864c"
-- Upstream publishes no signature. The release tarball is pinned by hash;
-- the hash matches Gentoo's Manifest (sha512).

metadata({
	name = "unixodbc",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "ODBC is an open specification for providing application developers with a predictable API with which to access Data Sources",
	website = "https://www.unixodbc.org/",
	git = "https://github.com/lurcher/unixODBC",
	-- The libraries are LGPL-2.1-or-later, the programs GPL-2.0-or-later.
	license = "GPL-2.0-or-later AND LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Peter Harvey, Nick Gorham and the unixODBC contributors",
		website = "https://www.unixodbc.org/",
	},
	bins = {
		"dltest",
		"isql",
		"iusql",
		"odbc_config",
		"odbcinst",
		"slencheck",
	},
	provides = { "libodbc.so", "libodbccr.so", "libodbcinst.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libodbc.so.2", "libodbccr.so.2", "libodbcinst.so.2" },
		hints = { dnf = "unixODBC", pacman = "unixodbc" },
	},
	backup = {
		"${usrroot}/etc/odbc.ini",
		"${usrroot}/etc/odbcinst.ini",
	},
	tags = { "c", "library", "database", "odbc" },
	sources = {
		{
			url = "https://github.com/lurcher/unixODBC/releases/download/v" .. version .. "/unixODBC-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/gcc",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/readline",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			-- libltdl, which Arch Linux packages on its own, is part of
			-- core/libtool.
			"zoi:@core/libtool",
			"zoi:@core/readline",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function prepare()
	-- As Arch Linux, the build system is regenerated with the host's
	-- autotools.
	cmd(
		[[
		cd "unixODBC-$VER"
		autoreconf -vfi
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux's PKGBUILD; the libtool edit prevents
	-- overlinking.
	cmd(
		[[
		cd "unixODBC-$VER"
		./configure \
			--prefix=/usr \
			--sysconfdir=/etc
		sed -i -e 's/ -shared / -Wl,-O1,--as-needed\0/g' libtool
		make -j"$(nproc)"
	]],
		opts
	)
end

function package()
	-- As Arch Linux: empty system-wide data source and driver lists, and no
	-- libtool archives or static libraries (makepkg's !libtool and
	-- !staticlibs).
	cmd(
		[[
		cd "unixODBC-$VER"
		make DESTDIR="$ROOT" install
		touch "$ROOT/etc/odbc.ini" "$ROOT/etc/odbcinst.ini"
		find "$ROOT/usr/lib" \( -name '*.la' -o -name '*.a' \) -delete
	]],
		opts
	)

	local src = "unixODBC-" .. version
	zlicense(src .. "/COPYING")
	zlicense(src .. "/exe/COPYING", "COPYING.GPL")
end

function test()
	-- Upstream's tests, as Arch Linux's check() runs them; then the staged
	-- library and tools, not ones the build host may have installed.
	cmd(
		[[
		make -C "unixODBC-$VER" -k check
		test -L "$ROOT/usr/lib/libodbc.so"
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/odbc_config" --version | grep -qx "$VER"
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/odbcinst" -j | grep -q "unixODBC $VER"
	]],
		opts
	)
	return true
end
