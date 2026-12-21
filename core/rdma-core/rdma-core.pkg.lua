local version = ZOI.VERSION or "66.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (which carries the prebuilt manual pages, so
-- pandoc is not needed), hashed from a download; Gentoo had not reached 66.0.
-- Arch Linux builds GitHub's archive of the tag.
local sha512 =
	"bc7a4940218b9665cc1299e5d9dd8ef9f0e9f078ebe77bbce607a7439054400863e7d7d2ac005404e6bba96f13da5920bac09ec555958b15a2bb6203bfb89f4f"

-- RDMA (InfiniBand, RoCE, iWARP) userspace: as Rocky Linux's rdma-core (its
-- libraries, providers, daemons and tools, which Rocky spreads over a dozen
-- packages), in Arch Linux's layout (/usr/bin, /usr/lib/rdma), with Arch's Red
-- Hat configuration files and dracut module. Without libdrm (DMA-buf support),
-- which comes with the desktop stack.

metadata({
	name = "rdma-core",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "RDMA userspace libraries, providers, daemons and tools",
	website = "https://github.com/linux-rdma/rdma-core",
	git = "https://github.com/linux-rdma/rdma-core",
	-- As Arch Linux (most code is dual licensed, GPL-2.0 or a BSD variant).
	license = "(GPL-2.0-or-later OR LicenseRef-OpenIB.org-BSD-MIT) AND (GPL-2.0-or-later OR BSD-2-Clause) AND CC0-1.0 AND MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The linux-rdma community",
		website = "https://github.com/linux-rdma/rdma-core",
	},
	-- main: the daemons (ibacm, iwpmd, rdma-ndd, srp_daemon), udev rules,
	-- units, configuration and tools
	-- libs: libibverbs, librdmacm, libibumad, libibmad, libibnetdisc and the
	-- verbs providers
	-- dev: their headers, .so links, pkg-config files and API manual pages
	-- python: pyverbs, the Python bindings
	sub_packages = { "main", "libs", "dev", "python" },
	main_subs = { "main" },
	sub_provides = {
		main = {},
		libs = {
			"libibverbs.so",
			"librdmacm.so",
			"libibumad.so",
			"libibmad.so",
			"libibnetdisc.so",
		},
		dev = {},
		python = {},
	},
	sub_backup = {
		main = { "${usrroot}/etc/rdma/rdma.conf", "${usrroot}/etc/rdma/mlx4.conf" },
		libs = {},
		dev = {},
		python = {},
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
			libs = { "libibverbs.so.1", "librdmacm.so.1" },
			hints = { dnf = "libibverbs librdmacm", pacman = "rdma-core", apt = "libibverbs1 librdmacm1t64" },
		},
	},
	tags = {
		"c",
		"library",
		"networking",
		"rdma",
		"hpc",
	},
	sources = {
		{
			url = "https://github.com/linux-rdma/rdma-core/releases/download/v" .. version .. "/rdma-core-" .. version .. ".tar.gz",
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
					"zoi:@core/gcc",
					"zoi:@core/libnl",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/python/cython",
					"zoi:@core/python/docutils",
					-- libudev, and the unit directory
					"zoi:@core/systemd",
					-- valgrind's annotations
					"zoi:@core/valgrind:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/glibc",
					"zoi:@core/libnl",
					"zoi:@core/perl",
					"zoi:@core/rdma-core:libs",
					"zoi:@core/systemd:libs",
				},
			},
			libs = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/libnl",
					"zoi:@core/systemd:libs",
				},
			},
			dev = {
				required = {
					"zoi:@core/rdma-core:libs",
				},
			},
			python = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/python",
					"zoi:@core/rdma-core:libs",
				},
			},
		},
	},
})

local src = "rdma-core-" .. version

function build()
	once.run("built", function()
		-- As Arch Linux, with the Red Hat files' paths made Parlex's first.
		sh.run(
			[[
			cd "$SRC"
			find kernel-boot/dracut redhat -type f -exec sed -i \
				-e 's|/usr/libexec|/usr/lib/rdma|g' -e 's|/usr/sbin|/usr/bin|g' -e 's|/sbin|/usr/bin|g' {} +
		]],
			{ SRC = src }
		)
		cmake.configure(src, "build", {
			"-DCMAKE_INSTALL_RUNDIR=/run",
			"-DCMAKE_INSTALL_SBINDIR=/usr/bin",
			"-DCMAKE_INSTALL_LIBEXECDIR=/usr/lib/rdma",
			"-DCMAKE_INSTALL_SYSCONFDIR=/etc",
			"-DCMAKE_INSTALL_MODPROBEDIR=/usr/lib/modprobe.d",
			"-DCMAKE_INSTALL_PERLDIR=/usr/share/perl5/vendor_perl",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, then each sub-package keeps its files (as Rocky
	-- Linux's %files lists them); no libtool archives.
	cmake.install("build")
	files.remove({ "etc/init.d", "usr/share/doc/rdma-core/tests" })
	if sub == "libs" then
		files.keep({ "usr/lib/lib*.so.*", "usr/lib/libibverbs" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/pkgconfig", "usr/lib/lib*.so", "usr/share/man/man3" })
	elseif sub == "python" then
		files.keep({ "usr/lib/python3*" })
	elseif sub == "main" then
		files.remove({ "usr/lib/lib*.so.*", "usr/lib/libibverbs", "usr/include", "usr/lib/pkgconfig", "usr/lib/lib*.so", "usr/share/man/man3", "usr/lib/python3*" })
		-- As Arch Linux: Red Hat's configuration and mlx4 setup, and the
		-- dracut module.
		sh.run(
			[[
			cd "$SRC"
			install -Dm644 redhat/rdma.conf "$ROOT/etc/rdma/rdma.conf"
			install -Dm755 redhat/rdma.mlx4-setup.sh "$ROOT/usr/lib/rdma/mlx4-setup.sh"
			install -Dm644 redhat/rdma.mlx4.conf "$ROOT/etc/rdma/mlx4.conf"
			install -Dm644 redhat/rdma.mlx4.sys.modprobe "$ROOT/usr/lib/modprobe.d/libmlx4.conf"
			install -Dm755 kernel-boot/dracut/50rdma/module-setup.sh "$ROOT/usr/lib/dracut/modules.d/50rdma/module-setup.sh"
		]],
			{ SRC = src }
		)
	end

	zlicense(src .. "/COPYING.md")
	zlicense(src .. "/COPYING.BSD_MIT")
	zlicense(src .. "/COPYING.BSD_FB")
	zlicense(src .. "/COPYING.GPL2")
end

function test(args)
	local sub = (args and args.sub) or "main"
	-- Upstream's tests need RDMA devices (as Arch Linux notes, none on a
	-- build machine): the staged libraries and tools are checked instead.
	local checks = {
		libs = [[ls "$ROOT"/usr/lib/libibverbs.so.1 "$ROOT"/usr/lib/librdmacm.so.1 "$ROOT"/usr/lib/libibverbs/]],
		main = [[test -x "$ROOT/usr/bin/ibv_devinfo"]],
		dev = [[
			test -f "$ROOT/usr/include/infiniband/verbs.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libibverbs librdmacm
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
