local version = ZOI.VERSION or "1.4.15"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The samba.org release tarball; the hash matches Alpine Linux's APKBUILD
-- (sha512), published for 1.4.15 (Arch Linux has 1.4.16 with a BLAKE2 sum
-- only). samba.org signs the uncompressed tar (.tar.asc), which Zoi cannot verify
-- against the compressed download.
local sha512 =
	"1d2aeffaa4192dbd05b6f6356e7ceed50c4c18ed7080f6ecc9b7731cd7875e9822feafe1c1b281fc369fcd01c972441b5aed4104a421f0f985925815bfa4ed09"

-- Samba's trivial database (like GDBM, with simultaneous writers), as Arch
-- Linux builds it, with the tdbtool, tdbdump, tdbbackup and tdbrestore tools,
-- their manual pages and the Python bindings. Split into:
--   main: libtdb.so.1, the tools and the Python module
--   dev:  the header, .so link and pkg-config file

metadata({
	name = "tdb",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Trivial database similar to GDBM but allowing simultaneous commits",
	website = "https://tdb.samba.org/",
	git = "https://git.samba.org/samba.git",
	license = "LGPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Samba Team",
		website = "https://www.samba.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "tdbbackup", "tdbdump", "tdbrestore", "tdbtool" },
		dev = {},
	},
	sub_provides = {
		main = { "libtdb.so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libtdb.so.1" },
			commands = { "tdbtool" },
			hints = { dnf = "libtdb", pacman = "tdb", apt = "libtdb1" },
		},
	},
	tags = { "c", "library", "database", "samba" },
	sources = {
		{
			url = "https://www.samba.org/ftp/tdb/tdb-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- The manual pages.
					"zoi:@core/docbook-xsl",
					"zoi:@core/gcc",
					"zoi:@core/libxslt",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
				},
				optional = {
					"zoi:@core/python:for the Python bindings",
				},
			},
			dev = {
				required = {
					"zoi:@main/tdb",
				},
			},
		},
	},
})

local src = "tdb-" .. version
local dev_files = { "usr/include", "usr/lib/libtdb.so", "usr/lib/pkgconfig" }
local flags = {}

function build()
	once.run("built", function()
		sh.run(
			[[
			cd "$SRC"
			./configure --prefix=/usr \
				--sysconfdir=/etc/samba \
				--localstatedir=/var \
				--disable-rpath-install \
				]] .. sh.words(flags),
			{ SRC = src }
		)
		sh.run([[make -C "$SRC" -j"$(nproc)"]], { SRC = src })
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[find "$ROOT" -name '*.la' -delete]])
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	-- The tarball has no licence file; the header carries the notice.
	zlicense(src .. "/include/tdb.h")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests, then the staged tools.
		main = [[
			make -C "$SRC" check
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			printf 'create zoi-test.tdb\ninsert zoi berg\nquit\n' | "$ROOT/usr/bin/tdbtool"
			"$ROOT/usr/bin/tdbdump" zoi-test.tdb | grep -q '"zoi'
			ls "$ROOT"/usr/share/man/man8/tdbtool.8* >/dev/null
		]],
		dev = [[pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" tdb]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
