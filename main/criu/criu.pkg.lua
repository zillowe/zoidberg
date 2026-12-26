local version = ZOI.VERSION or "4.3.1"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream publishes no tarball or signature; Arch Linux builds the tag from
-- git. This is GitHub's archive of the v4.3.1 tag, pinned by hash; it
-- matches Fedora's sources (sha512).
local sha512 =
	"18d0021eee0e03f28b2296a7d0e2c7a7928a9ae2df1f98f2ce585be6be51ee1f8798df3a462b0817609d38048713df62fd8aac9fe955b9f0fd19a04d0a0f8794"

-- CRIU, checkpoint and restore of running processes and containers (podman
-- container checkpoint, crun), as Arch Linux builds it: criu, crit, the
-- AMD GPU and CUDA plugins, libcriu and compel, the manual pages (asciidoc
-- and xmlto) and the pycriu and crit Python wheels, without LTO and
-- _FORTIFY_SOURCE (the parasite code is injected into other processes).
-- As Fedora, network locking during checkpoints uses nftables (libnftables)
-- instead of calling iptables, and LZ4 support (liblz4) is linked in.
-- Split as Fedora splits it:
--   main:   criu, criu-ns, the plugins and the manual pages [criu]
--   libs:   libcriu and libcompel [criu-libs]
--   dev:    headers, .so links, criu.pc and compel with its plugins
--           [criu-devel]
--   python: the pycriu module and crit, the image tool [python3-criu, crit]

metadata({
	name = "criu",
	repo = "main",
	version = version,
	revision = "2",
	-- No link-time optimisation, as Arch Linux (options=(!lto)).
	build_flags = {
		cflags = { remove = { "-flto=auto", "-ffat-lto-objects" } },
		ldflags = { remove = { "-flto=auto" } },
	},
	debug = { sub_package = true },
	description = "Utilities to checkpoint and restore processes in userspace",
	website = "https://criu.org",
	git = "https://github.com/checkpoint-restore/criu",
	-- As Fedora: the tools GPL-2.0-only, libcriu and its headers
	-- LGPL-2.1-only, some compel headers MIT.
	license = "GPL-2.0-only AND LGPL-2.1-only AND MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The CRIU contributors",
		website = "https://criu.org",
	},
	sub_packages = { "main", "libs", "dev", "python" },
	main_subs = { "main" },
	sub_bins = {
		main = { "criu", "criu-ns" },
		libs = {},
		dev = { "compel" },
		python = { "crit" },
	},
	sub_provides = {
		main = {},
		libs = { "libcriu.so", "libcompel.so" },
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
		main = {
			commands = { "criu" },
			hints = { dnf = "criu", pacman = "criu", apt = "criu" },
		},
		libs = {
			libs = { "libcriu.so.2" },
			hints = { dnf = "criu-libs", pacman = "criu", apt = "libcriu2" },
		},
	},
	tags = { "c", "containers", "checkpoint", "cli" },
	sources = {
		{
			url = "https://github.com/checkpoint-restore/criu/archive/v" .. version .. "/criu-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/asciidoc",
					"zoi:@core/gcc",
					"zoi:@core/gnutls",
					"zoi:@core/libbpf",
					"zoi:@core/libbsd:dev",
					"zoi:@core/libcap",
					"zoi:@core/libdrm",
					"zoi:@core/libnl",
					"zoi:@core/lz4",
					"zoi:@core/make",
					"zoi:@core/nftables",
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
					"zoi:@core/util-linux",
					"zoi:@core/xmlto",
					"zoi:@main/libnet",
					"zoi:@main/protobuf",
					"zoi:@main/protobuf:dev",
					"zoi:@main/protobuf-c:compiler",
					"zoi:@main/protobuf-c:dev",
					"zoi:@main/python/protobuf",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glibc",
					"zoi:@core/gnutls",
					"zoi:@core/libbpf",
					"zoi:@core/libbsd",
					"zoi:@core/libdrm",
					"zoi:@core/libnl",
					"zoi:@core/lz4",
					"zoi:@core/nftables",
					"zoi:@core/util-linux:libs",
					"zoi:@main/criu:libs",
					"zoi:@main/libnet",
					"zoi:@main/protobuf-c",
				},
				optional = {
					"zoi:@core/python: criu-ns",
					"zoi:@core/tar: checkpoints of containers' file systems",
				},
			},
			libs = {
				required = {
					"zoi:@core/glibc",
					"zoi:@main/protobuf-c",
				},
			},
			dev = {
				required = {
					"zoi:@main/criu",
					"zoi:@main/criu:libs",
				},
			},
			python = {
				required = {
					"zoi:@core/python",
					"zoi:@main/criu",
					"zoi:@main/python/protobuf",
				},
			},
		},
	},
})

local src = "criu-" .. version
-- Make variables for building and installing: merged /usr (criu in
-- /usr/bin), helpers and plugins under /usr/lib, nftables network locking.
local make_vars = [[
	PREFIX=/usr SBINDIR=/usr/bin LIBDIR=/usr/lib LIBEXECDIR=/usr/lib \
	PLUGINDIR=/usr/lib/criu RUNDIR=/run/criu PYTHON=python3 \
	NETWORK_LOCK_DEFAULT=NETWORK_LOCK_NFTABLES WERROR=0 V=1]]
-- As Arch Linux: no _FORTIFY_SOURCE and (options=(!lto)) no LTO.
local flags = [[
	export CFLAGS="$(printf '%s' "${CFLAGS:-}" | sed -e 's/-Wp,-D_FORTIFY_SOURCE=[0-9]//g' -e 's/-flto[^ ]*//g' -e 's/-ffat-lto-objects//g')"
	export LDFLAGS="$(printf '%s' "${LDFLAGS:-}" | sed -e 's/-flto[^ ]*//g')"
]]

-- Each sub-package's files, in order: a sub-package's paths are taken after
-- those of the ones before it, and main keeps what is left.
local order = { "python", "dev", "libs" }
local picks = {
	python = {
		"usr/bin/crit",
		"usr/lib/python3*",
		"usr/share/man/man1/crit.1",
	},
	dev = {
		"usr/bin/compel",
		"usr/include",
		"usr/lib/compel",
		"usr/lib/libcriu.so",
		"usr/lib/libcompel.so",
		"usr/lib/pkgconfig",
		"usr/share/man/man1/compel.1",
	},
	libs = {
		"usr/lib/libcriu.so.*",
		"usr/lib/libcompel.so.*",
	},
}

function build()
	once.run("built", function()
		sh.run(flags .. [[
			cd "$SRC"
			make ]] .. make_vars .. [[ criu crit amdgpu_plugin cuda_plugin docs
			python -m build --wheel --no-isolation crit
			python -m build --wheel --no-isolation --skip-dependency-check lib
		]], { SRC = src })
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	sh.run(flags .. [[
		cd "$SRC"
		# The wheels are installed below, as Arch Linux does, not with pip.
		make ]] .. make_vars .. [[ SKIP_PIP_INSTALL=1 DESTDIR="$ROOT" install
		python -m installer --destdir="$ROOT" crit/dist/*.whl
		python -m installer --destdir="$ROOT" lib/dist/*.whl
		# Static libraries are not shipped (Fedora removes them too).
		rm -f "$ROOT/usr/lib/libcriu.a" "$ROOT/usr/lib/libcompel.a"
		# An empty directory (as Arch Linux removes it).
		rm -rf "$ROOT/usr/include/compel/common/asm"
	]], { SRC = src })

	for _, name in ipairs(order) do
		if name == sub then
			files.keep(picks[name])
			break
		end
		files.remove(picks[name])
	end

	if sub == "main" then
		-- As Fedora: the directory for criu's service sockets.
		sh.run([[
			install -Dm644 "$PKGLUADIR/files/criu-tmpfiles.conf" "$ROOT/usr/lib/tmpfiles.d/criu.conf"
		]])
	end
	zlicense(src .. "/COPYING")
	zlicense(src .. "/images/LICENSE", "LICENSE.images")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's unit tests (as Arch Linux's check(); the zdtm suite
		-- needs root), then the staged tool, which reports its version and
		-- what this kernel supports without privileges.
		main = flags .. [[
			make -C "$SRC" ]] .. make_vars .. [[ unittest
			c="$ROOT/usr/bin/criu"
			"$c" --version | grep -qF "Version: $VER"
			test -x "$ROOT/usr/bin/criu-ns"
			test -f "$ROOT/usr/lib/criu/amdgpu_plugin.so"
			test -f "$ROOT/usr/lib/criu/cuda_plugin.so"
			test -x "$ROOT/usr/lib/criu/scripts/systemd-autofs-restart.sh"
			test -s "$ROOT/usr/share/man/man8/criu.8"
			readelf -d "$c" | grep -q 'libnftables\.so'
		]],
		libs = [[
			test -e "$ROOT/usr/lib/libcriu.so.2"
			ls "$ROOT"/usr/lib/libcompel.so.* >/dev/null
		]],
		dev = [[
			test -f "$ROOT/usr/include/criu/criu.h"
			test -f "$ROOT/usr/lib/compel/std.lib.a"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion criu)" = "$VER"
		]],
		python = [=[
			site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
			PYTHONPATH="$site" python3 -c 'import pycriu, pycriu.images; import crit'
			test -x "$ROOT/usr/bin/crit"
		]=],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
