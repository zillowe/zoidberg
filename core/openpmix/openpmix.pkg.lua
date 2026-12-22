local version = ZOI.VERSION or "5.0.12"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha512sums. Upstream publishes no signature.
local sha512 =
	"0a6d7d6f1a0cce3ee4249c77a374d90151e1136f7384787de5d01a6bdeb4ea035d46248c38fbafe84af88ba8ef0e43d4243e2757a9a0158664dab275438dd941"

-- Process Management Interface for Exascale (PMIx), the reference
-- implementation: as Rocky Linux's pmix, pmix-devel and pmix-tools, with Arch
-- Linux's configuration directory. The 5.x series, which Open MPI 5.0 is
-- tested with (as Arch Linux). With MUNGE authentication (the psec/munge
-- component, as Rocky Linux; Arch Linux builds without it).

metadata({
	name = "openpmix",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Reference implementation of the Process Management Interface for Exascale (PMIx)",
	website = "https://openpmix.github.io/",
	git = "https://github.com/openpmix/openpmix",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The OpenPMIx project",
		website = "https://openpmix.github.io/",
	},
	-- main: the pmix_info, palloc, pattrs, pevent, plookup, pps and pquery
	-- tools
	-- libs: libpmix, its components and help texts
	-- dev: its headers, libpmix.so, pkg-config file, API manual pages and
	-- documentation
	sub_packages = { "main", "libs", "dev" },
	main_subs = { "main" },
	sub_provides = {
		main = {},
		libs = { "libpmix.so" },
		dev = {},
	},
	sub_backup = {
		main = {},
		libs = { "${usrroot}/etc/openpmix/pmix-mca-params.conf" },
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
		libs = {
			libs = { "libpmix.so.2" },
			hints = { dnf = "pmix", pacman = "openpmix", apt = "libpmix2t64" },
		},
	},
	tags = { "c", "library", "hpc" },
	sources = {
		{
			url = "https://github.com/openpmix/openpmix/releases/download/v" .. version .. "/pmix-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/hwloc:dev",
					"zoi:@core/libevent",
					"zoi:@core/make",
					"zoi:@core/munge",
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/openpmix:libs",
				},
			},
			libs = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/hwloc:libs",
					"zoi:@core/libevent",
					"zoi:@core/munge",
					"zoi:@core/zlib",
				},
			},
			dev = {
				required = {
					"zoi:@core/openpmix:libs",
				},
			},
		},
	},
})

local src = "pmix-" .. version

function build()
	once.run("built", function()
		sh.run([[printf 'export HOSTNAME=buildhost USER=builduser\n' > .build-env]])
		sh.run(
			[[
			. ./.build-env
			cd "$SRC"
			./configure --prefix=/usr --sysconfdir=/etc/openpmix --disable-static --enable-ipv6 \
				--with-munge --enable-wrapper-rpath=no --enable-wrapper-runpath=no
		]],
			{ SRC = src }
		)
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, then each sub-package keeps its files (as Rocky
	-- Linux's %files lists them); no libtool archives.
	autotools.install(src)
	files.remove({ "usr/lib/*.la", "usr/lib/pmix/*.la" })
	if sub == "libs" then
		files.keep({ "usr/lib/libpmix.so.*", "usr/lib/pmix", "usr/share/pmix", "etc/openpmix" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/pkgconfig", "usr/lib/libpmix.so", "usr/share/man/man3", "usr/share/doc" })
	elseif sub == "main" then
		files.remove({ "usr/lib/libpmix.so.*", "usr/lib/pmix", "usr/share/pmix", "etc/openpmix", "usr/include", "usr/lib/pkgconfig", "usr/lib/libpmix.so", "usr/share/man/man3", "usr/share/doc" })
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	-- Upstream's tests (as Arch Linux's check), once.
	if sub == "libs" then
		sh.run([[. ./.build-env && make -k -C "$SRC" check]], { SRC = src })
	end
	local checks = {
		-- The MUNGE component links libmunge (built into libpmix or as a
		-- component DSO).
		libs = [[
			for f in "$ROOT"/usr/lib/libpmix.so.* "$ROOT"/usr/lib/pmix/*.so; do
				[ -e "$f" ] && readelf -d "$f"
			done | grep -F 'libmunge.so'
		]],
		-- (Its messages are the libs sub-package's, so read from the sources.)
		main = [[
			PMIX_PKGDATADIR="$PWD/$SRC/src/tools/pmix_info" LD_LIBRARY_PATH="$PWD/$SRC/src/.libs" \
				"$ROOT/usr/bin/pmix_info" | grep -F "$VER"
		]],
		dev = [[
			test -f "$ROOT/usr/include/pmix.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" pmix
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
