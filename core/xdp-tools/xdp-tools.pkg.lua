local version = ZOI.VERSION or "1.6.3"
local files = REQUIRE("files")
local sh = REQUIRE("sh")
-- Upstream publishes no signature; this is GitHub's archive of the v1.6.3
-- tag, as Arch Linux uses it. The hash matches Arch Linux's PKGBUILD
-- (sha512).
local sha512 =
	"13c045af6a039cfcfbd5987a34c613a4f8767a1371d5d954d51fdaeed8dc8649388f87dd209135bfa5d6f759a9ee8316ee2b4e6779c3c16869d9f1d046bb4713"

-- Utilities for XDP (eXpress Data Path) programs and libxdp, the library
-- that loads several XDP programs on one interface through a dispatcher
-- and manages AF_XDP sockets (QEMU's AF_XDP network backend uses it).
-- Built as Arch Linux builds it: PRODUCTION, a shared libxdp
-- (DYNAMIC_LIBXDP), the system @core/libbpf (FORCE_SYSTEM_LIBBPF), BPF
-- programs compiled with Clang, libpcap for xdpdump, and bpftool
-- (@core/linux-tools:bpf) for xdp-bench, xdp-forward, xdp-monitor and
-- xdp-trafficgen. Upstream's tests load programs into network namespaces
-- as root; test() checks the staged tools, library and BPF objects.
-- Split as Arch Linux's pkgbase:
--   main:   the tools, their BPF programs and manual pages [xdp-tools]
--   libxdp: the library, its dispatcher and AF_XDP BPF programs, headers,
--           pkg-config file and manual page [libxdp]

metadata({
	name = "xdp-tools",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Utilities and example programs for use with XDP",
	website = "https://github.com/xdp-project/xdp-tools",
	git = "https://github.com/xdp-project/xdp-tools",
	license = "GPL-2.0-only AND (LGPL-2.1-only OR BSD-2-Clause)",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The XDP project",
		website = "https://github.com/xdp-project",
	},
	sub_packages = { "main", "libxdp" },
	main_subs = { "main" },
	sub_bins = {
		main = {
			"xdp-bench",
			"xdp-filter",
			"xdp-forward",
			"xdp-loader",
			"xdp-monitor",
			"xdp-trafficgen",
			"xdpdump",
		},
		libxdp = {},
	},
	sub_provides = {
		main = {},
		libxdp = { "libxdp.so" },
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
			commands = { "xdp-loader", "xdp-filter" },
			hints = { dnf = "xdp-tools", pacman = "xdp-tools", apt = "xdp-tools" },
		},
		libxdp = {
			libs = { "libxdp.so.1" },
			hints = { dnf = "libxdp", pacman = "libxdp", apt = "libxdp1" },
		},
	},
	tags = { "c", "network", "bpf", "xdp", "library" },
	sources = {
		{
			url = "https://github.com/xdp-project/xdp-tools/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "xdp-tools-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/elfutils:libelf",
					"zoi:@core/gcc",
					"zoi:@core/libbpf",
					"zoi:@core/libpcap",
					"zoi:@core/linux-api-headers",
					"zoi:@core/linux-tools:bpf",
					"zoi:@core/llvm",
					"zoi:@core/llvm:clang",
					"zoi:@core/m4",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/elfutils:libelf",
					"zoi:@core/glibc",
					"zoi:@core/libbpf",
					"zoi:@core/libpcap",
					"zoi:@core/xdp-tools:libxdp",
				},
			},
			libxdp = {
				required = {
					"zoi:@core/elfutils:libelf",
					"zoi:@core/glibc",
					"zoi:@core/libbpf",
				},
			},
		},
	},
})

local src = "xdp-tools-" .. version
-- Arch Linux's make environment.
local env = [[
	export PRODUCTION=1 DYNAMIC_LIBXDP=1 FORCE_SYSTEM_LIBBPF=1
	export PREFIX=/usr SBINDIR=/usr/bin
]]
-- What Arch Linux removes from xdp-tools (libxdp's files).
local libxdp_files = {
	"usr/share/xdp-tools",
	"usr/lib/libxdp*",
	"usr/lib/bpf/xdp-dispatcher*",
	"usr/lib/bpf/xsk_*",
	"usr/lib/pkgconfig",
	"usr/include",
	"usr/share/man/man3",
}

function build()
	sh.run(env .. [[
		cd "$SRC"
		./configure
		grep -q 'HAVE_FEATURES+=BPFTOOL' config.mk
		make V=1
	]], { SRC = src })
end

function package(args)
	local sub = (args and args.sub) or "main"

	if sub == "main" then
		sh.run(env .. [[
			export DESTDIR="$ROOT"
			make -C "$SRC" install V=1
		]], { SRC = src })
		files.remove(libxdp_files)
	elseif sub == "libxdp" then
		sh.run(env .. [[
			export DESTDIR="$ROOT"
			make -C "$SRC" libxdp_install V=1
		]], { SRC = src })
	end

	zlicense(src .. "/LICENSE")
	for _, f in ipairs({ "BSD-2-Clause", "GPL-2.0", "LGPL-2.1" }) do
		zlicense(src .. "/LICENSES/" .. f, f)
	end
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged tools answer and are linked against the shared
		-- libxdp; xdp-filter's BPF programs are BPF objects.
		main = [[
			# libxdp is in its own sub-package.
			export LD_LIBRARY_PATH="$PWD/$SRC/lib/libxdp"
			for b in xdp-bench xdp-filter xdp-forward xdp-loader xdp-monitor xdp-trafficgen xdpdump; do
				test -x "$ROOT/usr/bin/$b"
			done
			"$ROOT/usr/bin/xdp-loader" --help 2>&1 | grep -q 'load'
			readelf -d "$ROOT/usr/bin/xdp-loader" | grep -q 'libxdp.so'
			for o in "$ROOT"/usr/lib/bpf/xdpfilt_*.o; do
				readelf -h "$o" | grep -q 'Linux BPF'
			done
			ls "$ROOT"/usr/share/man/man8/xdp-loader.8* >/dev/null
		]],
		-- The dispatcher is a BPF object, and a program built against the
		-- staged library opens it.
		libxdp = [[
			readelf -h "$ROOT/usr/lib/bpf/xdp-dispatcher.o" | grep -q 'Linux BPF'
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libxdp)" = "$VER"
			w="$(mktemp -d "$PWD/libxdp-test.XXXXXX")"
			cat > "$w/t.c" <<'C'
#include <xdp/libxdp.h>
int main(int argc, char **argv)
{
	struct xdp_program *p = xdp_program__open_file(argv[1], NULL, NULL);
	if (libxdp_get_error(p))
		return 1;
	xdp_program__close(p);
	return 0;
}
C
			gcc -I"$ROOT/usr/include" "$w/t.c" -o "$w/t" -L"$ROOT/usr/lib" -lxdp -lbpf
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$w/t" "$ROOT/usr/lib/bpf/xdp-dispatcher.o"
			rm -rf "$w"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
