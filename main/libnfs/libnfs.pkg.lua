local version = ZOI.VERSION or "7.0.2"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the libnfs-7.0.2 tag, as Arch Linux downloads it.
-- Upstream signs nothing; the hash is the one in Arch Linux's PKGBUILD
-- (sha512sums), the same as Fedora's sources file.
local sha512 =
	"722d7a65090153a9892749fc7b9513d86a75534f7ea49ad4ce18c3360c3740b0c7255e4510fd956215eb25f807fbdc668c1af0262a4cc87de678561198448f8b"

-- Client library for NFS shares (gvfs-nfs, KDE's kio-extras), as Arch Linux
-- builds it: TLS (GnuTLS) and Kerberos (krb5) support, multithreading, the
-- nfs-cat, nfs-cp, nfs-ls and nfs-stat utilities and their manual pages.
-- Split into:
--   main: libnfs.so, the utilities and their manual pages
--   dev:  its headers, libnfs.so, pkg-config file and CMake files

metadata({
	name = "libnfs",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Client library for accessing NFS shares",
	website = "https://github.com/sahlberg/libnfs",
	git = "https://github.com/sahlberg/libnfs",
	-- The library LGPL-2.1-or-later, the utilities GPL-3.0-or-later.
	license = "LGPL-2.1-or-later AND GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Ronnie Sahlberg and the libnfs contributors",
		website = "https://github.com/sahlberg",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "nfs-cat", "nfs-cp", "nfs-ls", "nfs-stat" },
		dev = {},
	},
	sub_provides = {
		main = { "libnfs.so" },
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
			hints = { dnf = "libnfs", pacman = "libnfs", apt = "libnfs16" },
		},
	},
	tags = { "c", "library", "nfs", "network", "filesystem" },
	sources = {
		{
			url = "https://github.com/sahlberg/libnfs/archive/libnfs-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cmake",
					-- The manual pages (xsltproc and the DocBook stylesheets).
					"zoi:@core/docbook-xsl",
					"zoi:@core/gcc",
					"zoi:@core/gnutls",
					"zoi:@core/krb5",
					"zoi:@core/libxslt",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/gnutls",
					"zoi:@core/krb5",
				},
			},
			dev = {
				required = {
					"zoi:@main/libnfs",
				},
			},
		},
	},
})

local src = "libnfs-libnfs-" .. version
local dev_files = { "usr/include", "usr/lib/libnfs.so", "usr/lib/pkgconfig", "usr/lib/cmake" }

function build()
	once.run("built", function()
		cmake.configure(src, "build", { "-DENABLE_DOCUMENTATION=ON", "-DENABLE_UTILS=ON", "-DENABLE_MULTITHREADING=ON" })
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			ls "$ROOT"/usr/lib/libnfs.so.* >/dev/null
			readelf -d "$ROOT"/usr/lib/libnfs.so.*.* | grep -q 'libgnutls'
			"$ROOT/usr/bin/nfs-ls" 2>&1 | grep -qi 'usage'
			ls "$ROOT"/usr/share/man/man1/nfs-ls.1* >/dev/null
		]],
		dev = [[
			test -f "$ROOT/usr/include/nfsc/libnfs.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libnfs
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
