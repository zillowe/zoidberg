-- The tools in the kernel's sources (tools/), as Arch Linux's linux-tools,
-- each a sub-package. The same release and source checks as @core/linux,
-- without its Parlex patchset, which touches none of them.
local version = ZOI.VERSION or "7.3.11"
local base_ver = string.match(version, "^(%d+%.%d+)") or "7.3"
-- linux-<base>.tar.xz and patch-<version>.xz, as @core/linux pins them.
local base_sha512 =
	"14b99ea7cc2adc0798a183ac5f3e184587f2496c3b2d1d53b625574389891c69e8be375b5d03875fe859b09ac9314aa15da604087274ba815671135bd6a0e590"
-- The stable patch has no signature of its own; kernel.org's checksum
-- autosigner (B8868C80BA62A1FFFAF5FDA9632D3A06589DA6B1) signs
-- v7.x/sha256sums.asc, which lists this sha256 (as in @core/linux).
local patch_sha256 = "7a7aae6b19978e8131960787c1d12beaede28143abb5885ecef5bc9e9104a7ee"
local patch_sha512 =
	"e07eeb535217fa2d0848332c6ecd95d8e3959c2e6bf67eb38443c37700862621bfa92f29fd6d5ee28147f419b1a9c01d68f11bf7873dc3e2505fbe32f24def3f"
-- Greg Kroah-Hartman signs the kernel.org tarballs.
local signing_key = "647F28654894E3BD457199BE38DBBDC86092693E"

-- kernel.org's mirrors of the v<major>.x directory.
local kernel_dir = "/pub/linux/kernel/v" .. string.match(base_ver, "^%d+") .. ".x/"
local function kernel_org(file)
	return {
		"https://cdn.kernel.org" .. kernel_dir .. file,
		"https://mirrors.edge.kernel.org" .. kernel_dir .. file,
		"https://www.kernel.org" .. kernel_dir .. file,
	}
end
local kernel_sources = {
	{
		url = kernel_org("linux-" .. base_ver .. ".tar.xz"),
		sha512 = base_sha512,
		-- kernel.org signs the uncompressed tar.
		sig = kernel_org("linux-" .. base_ver .. ".tar.sign"),
		sig_decompressed = true,
		keys = { signing_key },
	},
}
-- The stable patch from <base> to <upstream>, unless they are the same.
if version ~= base_ver then
	table.insert(kernel_sources, {
		url = kernel_org("patch-" .. version .. ".xz"),
		sha512 = patch_sha512,
		sha256 = patch_sha256,
	})
end

metadata({
	name = "tools",
	repo = "core/linux",
	version = version,
	revision = "1",
	-- No link-time optimisation, as Arch Linux (options=(!lto)): perf does
	-- not link with it (undefined reference to __cxa_demangle).
	build_flags = {
		cflags = { remove = { "-flto=auto", "-ffat-lto-objects" } },
		ldflags = { remove = { "-flto=auto" } },
	},
	debug = { sub_package = true },
	description = "Tools from the Linux kernel sources: BPF, perf, CPU power, USB over IP and Hyper-V",
	website = "https://kernel.org",
	git = "https://git.kernel.org/pub/scm/linux/kernel/git/stable/linux.git",
	license = "GPL-2.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Linux kernel developers",
		website = "https://kernel.org",
	},
	-- bpf:       bpftool and the BPF filter tools
	-- cpupower:  CPU frequency and idle states, and libcpupower
	-- perf:      performance analysis
	-- turbostat: CPU frequency, power and temperature
	-- usbip:     sharing USB devices over the network; it loads its kernel
	--            modules at boot, so it is only installed when asked for
	-- hyperv:    the Hyper-V guest daemons (key-value pairs, volume shadow
	--            copy, file copy; Arch Linux's hyperv), for Hyper-V guests,
	--            so it is only installed when asked for
	sub_packages = { "bpf", "cpupower", "perf", "turbostat", "usbip", "hyperv" },
	main_subs = { "bpf", "cpupower", "perf", "turbostat" },
	sub_bins = {
		bpf = { "bpf_asm", "bpf_dbg", "bpf_jit_disasm", "bpftool" },
		cpupower = { "cpupower" },
		perf = { "perf", "trace" },
		turbostat = { "turbostat" },
		usbip = { "usbip", "usbipd" },
		-- hv_fcopy_uio_daemon is built for x86 only (upstream's Makefile).
		hyperv = { "hv_fcopy_uio_daemon", "hv_kvp_daemon", "hv_vss_daemon", "lsvmbus" },
	},
	sub_provides = {
		bpf = {},
		cpupower = { "libcpupower.so" },
		perf = {},
		turbostat = {},
		usbip = { "libusbip.so" },
		hyperv = {},
	},
	sub_backup = {
		bpf = {},
		cpupower = { "${usrroot}/etc/default/cpupower-service.conf" },
		perf = {},
		turbostat = {},
		usbip = {},
		hyperv = {},
	},
	-- core/bpf was a package of its own.
	-- Zoi before 1.35.5 only knows `replaces`, and moves it to the whole
	-- package.
	replaces = { "@core/linux-tools<=7.3.9", "@core/bpf<=7.3.9" },
	sub_replaces = {
		bpf = { "@core/bpf<=7.3.9" },
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	ci = {
		-- perf builds its BPF programs and event tables.
		tags = {
			["linux-amd64"] = "saas-linux-large-amd64",
			linux = "saas-linux-large-amd64",
		},
	},
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		bpf = {
			commands = { "bpftool" },
			hints = { dnf = "bpftool", pacman = "bpf" },
		},
		cpupower = {
			commands = { "cpupower" },
			hints = { dnf = "kernel-tools", pacman = "cpupower" },
		},
		perf = {
			commands = { "perf" },
			hints = { dnf = "perf", pacman = "perf" },
		},
		turbostat = {
			commands = { "turbostat" },
			hints = { dnf = "kernel-tools", pacman = "turbostat" },
		},
		usbip = {
			commands = { "usbip" },
			hints = { dnf = "usbip", pacman = "usbip", apt = "usbip" },
		},
		hyperv = {
			commands = { "hv_kvp_daemon" },
			hints = { dnf = "hyperv-daemons", pacman = "hyperv", apt = "hyperv-daemons" },
		},
	},
	tags = { "c", "cli", "kernel", "bpf", "performance", "power", "usb", "hyperv" },
	quiet = { "build" },
	sources = kernel_sources,
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/asciidoc",
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					-- perf's CTF conversion (babeltrace2-ctf-writer)
					"zoi:@core/babeltrace2:dev",
					"zoi:@core/binutils",
					"zoi:@core/bison",
					"zoi:@core/elfutils",
					"zoi:@core/elfutils:libelf",
					"zoi:@core/findutils",
					"zoi:@core/flex",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/libcap",
					"zoi:@core/libtool",
					"zoi:@core/libpfm:dev",
					"zoi:@core/libtraceevent",
					"zoi:@core/llvm",
					"zoi:@core/llvm:clang",
					"zoi:@core/make",
					"zoi:@core/numactl",
					"zoi:@core/openssl",
					"zoi:@core/patch",
					"zoi:@core/pciutils",
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/python/docutils",
					"zoi:@core/python/setuptools",
					"zoi:@core/readline",
					"zoi:@core/slang",
					-- libudev, for usbip
					"zoi:@core/systemd",
					"zoi:@core/xmlto",
					"zoi:@core/xz",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
					-- perf's disassembler
					"zoi:@main/capstone",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
		sub_packages = {
			bpf = {
				required = {
					"zoi:@core/binutils",
					"zoi:@core/elfutils:libelf",
					"zoi:@core/glibc",
					"zoi:@core/libcap",
					"zoi:@core/llvm:libs",
					"zoi:@core/readline",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
				},
			},
			cpupower = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/glibc",
					"zoi:@core/pciutils",
				},
			},
			perf = {
				required = {
					-- libbabeltrace2-ctf-writer, for perf data convert --to-ctf
					"zoi:@core/babeltrace2",
					"zoi:@core/bash",
					-- objdump and addr2line, for annotated code
					"zoi:@core/binutils",
					"zoi:@core/elfutils",
					"zoi:@core/elfutils:libelf",
					"zoi:@core/glibc",
					"zoi:@core/libcap",
					-- libpfm4 event names (perf stat -e, perf record -e)
					"zoi:@core/libpfm",
					"zoi:@core/libtraceevent",
					"zoi:@core/numactl",
					"zoi:@core/openssl",
					"zoi:@core/perl",
					"zoi:@core/python",
					"zoi:@core/slang",
					"zoi:@core/xz",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
					"zoi:@main/capstone",
				},
			},
			turbostat = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/libcap",
				},
			},
			usbip = {
				required = {
					"zoi:@core/glibc",
					-- libudev
					"zoi:@core/systemd:libs",
				},
				optional = {
					"zoi:@core/hwdata: names of USB devices",
				},
			},
			hyperv = {
				required = {
					"zoi:@core/glibc",
				},
				optional = {
					"zoi:@core/python: lsvmbus, which lists the VMBus devices",
				},
			},
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = {
	check = true,
	env = { VER = version, BASE = base_ver },
}

-- perf's make options, the same when building and installing, as Arch
-- Linux's: no SystemTap probes, LLVM only to build the BPF programs,
-- Capstone (@main/capstone) for disassembly and libpfm4 (@core/libpfm) for
-- hardware event names (LIBPFM4=1), and Babeltrace 2's CTF writer
-- (@core/babeltrace2) for `perf data convert --to-ctf` (Arch Linux builds
-- without it). GTK is not built in (perf's GTK UI is off in Arch too).
local perf_make = [[
	perf_make() {
		make -f Makefile.perf -j"$(nproc)" prefix=/usr lib=lib/perf perfexecdir=lib/perf \
			PYTHON=python PYTHON_CONFIG=python-config WERROR=0 \
			NO_SDT=1 NO_LIBLLVM=1 BUILD_BPF_SKEL=1 LIBPFM4=1 \
			EXTRA_CFLAGS="-Wno-error=discarded-qualifiers" "$@"
	}
]]

-- cpupower's, likewise.
local cpupower_make = [[
	cpupower_make() {
		make VERSION="$VER" DEBUG=false bindir=/usr/bin sbindir=/usr/bin libdir=/usr/lib \
			libexecdir=/usr/lib/systemd/scripts confdir=/etc/default/ \
			mandir=/usr/share/man docdir=/usr/share/doc/cpupower "$@"
	}
]]

function prepare()
	if UTILS.FS.exists(BUILD_DIR .. "/.zoi-prepared") then
		return
	end
	cmd(
		[[
		if [ "$VER" != "$BASE" ]; then
			mv "linux-$BASE" "linux-$VER"
			xz -dc "patch-$VER.xz" | patch -d "linux-$VER" -Np1 -s
		fi
		cd "linux-$VER"
		# As Arch Linux: perf's version without a git checkout, and usbip
		# without its -Werror.
		printf '#!/bin/sh\necho "#define PERF_VERSION \\"%s\\"" > "${1:-.}/PERF-VERSION-FILE"\n' "$VER" \
			> tools/perf/util/PERF-VERSION-GEN
		sed -i 's/-Wall -Werror -Wextra/-fcommon/' tools/usb/usbip/configure.ac
		touch ../.zoi-prepared
	]],
		opts
	)
end

function build()
	-- build() runs again for every sub-package in the same build directory;
	-- the first run builds everything.
	if UTILS.FS.exists(BUILD_DIR .. "/.zoi-built") then
		return
	end
	-- As Arch Linux: bpftool (and its man pages) first in its own
	-- directory, then the other BPF tools, without runqslower (which needs a
	-- kernel image).
	cmd(
		perf_make .. cpupower_make .. [[
		cd "linux-$VER/tools"
		(cd bpf && make -j1 -C bpftool all doc && make -W runqslower)
		# One target each: perf's Makefile skips `all` when another is named.
		(cd perf && perf_make all && perf_make man)
		(cd power/cpupower && cpupower_make)
		(cd power/x86/turbostat && make)
		(
			cd usb/usbip
			./autogen.sh
			./configure --prefix=/usr --sbindir=/usr/bin --disable-static
			make
		)
		# As Arch Linux: the KVP daemon runs its helper scripts from
		# /usr/lib/hypervkvpd.
		(cd hv && CFLAGS="${CFLAGS:-} -DKVP_SCRIPTS_PATH=\\\"/usr/lib/hypervkvpd/\\\"" make)
		touch "$OLDPWD/.zoi-built"
	]],
		opts
	)
end

function package(args)
	local sub = (args and args.sub) or "bpf"

	if sub == "bpf" then
		cmd(
			[[
			cd "linux-$VER/tools/bpf"
			make -W runqslower_install install prefix=/usr DESTDIR="$ROOT"
			mv "$ROOT/usr/sbin/bpftool" "$ROOT/usr/bin/bpftool"
			rmdir "$ROOT/usr/sbin"
			make -C bpftool doc-install prefix=/usr/share DESTDIR="$ROOT"
		]],
			opts
		)
	elseif sub == "perf" then
		cmd(
			perf_make .. [[
			cd "linux-$VER/tools/perf"
			perf_make DESTDIR="$ROOT" install
			# On its own: in a parallel make it does not wait for the headers
			# it needs.
			perf_make DESTDIR="$ROOT" install-python_ext
			for dir in "$ROOT/etc" "$ROOT/usr/etc"; do
				[ -f "$dir/bash_completion.d/perf" ] || continue
				install -Dm644 "$dir/bash_completion.d/perf" \
					"$ROOT/usr/share/bash-completion/completions/perf"
				rm -r "$dir"
			done
			find "$ROOT/usr/share" -type f -exec chmod a-x {} +
		]],
			opts
		)
	elseif sub == "cpupower" then
		cmd(
			cpupower_make .. [[
			cd "linux-$VER/tools/power/cpupower"
			cpupower_make DESTDIR="$ROOT" install
		]],
			opts
		)
	elseif sub == "turbostat" then
		cmd([[make -C "linux-$VER/tools/power/x86/turbostat" install DESTDIR="$ROOT"]], opts)
	elseif sub == "usbip" then
		-- Arch Linux's: the modules a server needs, and a unit for it.
		cmd(
			[[
			make -C "linux-$VER/tools/usb/usbip" install DESTDIR="$ROOT"
			rm -f "$ROOT"/usr/lib/libusbip.la
			install -d "$ROOT/usr/lib/modules-load.d"
			printf 'usbip-core\nusbip-host\n' > "$ROOT/usr/lib/modules-load.d/usbip.conf"
			install -Dm644 "$PKGLUADIR/files/usbipd.service" \
				"$ROOT/usr/lib/systemd/system/usbipd.service"
		]],
			opts
		)
	elseif sub == "hyperv" then
		-- Arch Linux's install, with a unit per daemon. The units only run
		-- on Hyper-V (ConditionVirtualization=microsoft) and when their
		-- VMBus device is there; the udev rule starts them when the
		-- device appears, as Fedora's hyperv-daemons does, so a guest
		-- needs no manual enabling (Arch Linux leaves that to the user).
		cmd(
			[[
			# With build()'s flags: others make it compile again, without
			# the scripts' path.
			CFLAGS="${CFLAGS:-} -DKVP_SCRIPTS_PATH=\\\"/usr/lib/hypervkvpd/\\\"" \
				make -C "linux-$VER/tools/hv" install DESTDIR="$ROOT" sbindir=/usr/bin libexecdir=/usr/lib
			rmdir "$ROOT/var/lib" "$ROOT/var" 2>/dev/null || true
			for unit in hv_kvp_daemon hv_vss_daemon; do
				install -Dm644 "$PKGLUADIR/files/$unit.service" \
					"$ROOT/usr/lib/systemd/system/$unit.service"
			done
			if [ -e "$ROOT/usr/bin/hv_fcopy_uio_daemon" ]; then
				install -Dm644 "$PKGLUADIR/files/hv_fcopy_uio_daemon.service" \
					"$ROOT/usr/lib/systemd/system/hv_fcopy_uio_daemon.service"
			fi
			install -Dm644 "$PKGLUADIR/files/70-hyperv-daemons.rules" \
				"$ROOT/usr/lib/udev/rules.d/70-hyperv-daemons.rules"
		]],
			opts
		)
	end

	-- Every sub-package carries the license.
	zlicense("linux-" .. version .. "/COPYING")
	zlicense("linux-" .. version .. "/LICENSES/preferred/GPL-2.0")
end

function test(args)
	local sub = (args and args.sub) or "bpf"
	local checks = {
		bpf = [["$ROOT/usr/bin/bpftool" version]],
		-- Built with what it needs to read trace events, draw its TUI,
		-- disassemble, name hardware events (libpfm4) and write CTF.
		perf = [[
			"$ROOT/usr/bin/perf" --version | grep -qF "$VER"
			"$ROOT/usr/bin/perf" version --build-options | tee features.txt
			for feature in libelf libtraceevent libslang libcapstone libpfm4 babeltrace2-ctf-writer; do
				grep -E "^ *$feature: .*\[ *on *\]" features.txt
			done
		]],
		cpupower = [[
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/cpupower" --version | grep -qF "$VER"
			test -f "$ROOT/etc/default/cpupower-service.conf"
			test -f "$ROOT/usr/lib/systemd/system/cpupower.service"
			test -x "$ROOT/usr/lib/systemd/scripts/cpupower" ||
				grep -q 'ExecStart=.*bash' "$ROOT/usr/lib/systemd/system/cpupower.service"
		]],
		turbostat = [["$ROOT/usr/bin/turbostat" --version 2>&1 | grep -qi turbostat]],
		usbip = [[
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/usbip" version
			test -x "$ROOT/usr/bin/usbipd"
		]],
		-- The daemons, the KVP helper scripts where the daemon looks for
		-- them, and units that only run on Hyper-V.
		hyperv = [[
			test -x "$ROOT/usr/bin/hv_kvp_daemon"
			test -x "$ROOT/usr/bin/hv_vss_daemon"
			test -x "$ROOT/usr/bin/lsvmbus"
			strings "$ROOT/usr/bin/hv_kvp_daemon" | grep -qF /usr/lib/hypervkvpd/
			test -x "$ROOT/usr/lib/hypervkvpd/hv_get_dns_info"
			for unit in "$ROOT"/usr/lib/systemd/system/hv_*.service; do
				grep -q '^ConditionVirtualization=microsoft' "$unit"
			done
			case "$(uname -m)" in
				x86_64 | i?86)
					test -x "$ROOT/usr/bin/hv_fcopy_uio_daemon"
					test -f "$ROOT/usr/lib/systemd/system/hv_fcopy_uio_daemon.service"
					;;
			esac
		]],
	}
	cmd(checks[sub], opts)
	return true
end
